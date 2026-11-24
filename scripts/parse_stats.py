#!/usr/bin/env python3
"""Extrae métricas de los ``stats.txt`` de gem5 y genera CSV y gráficos.

Contrato de salida: STDOUT contiene SOLAMENTE el CSV; todo logging va a STDERR.

REQUISITO CLAVE: sólo se parsea el bloque de estadísticas de la ROI, nunca el
volcado de inicialización ni el final. gem5 escribe varios bloques entre
``---------- Begin Simulation Statistics ----------`` y
``---------- End Simulation Statistics ----------``; el índice del bloque ROI es
configurable con ``ROI_BLOCK_INDEX`` / ``--roi-block`` (0-based).

Índice 0 = ROI verificado contra stats.txt reales de gem5 v26.0.0.0-2-ge97d8fbfbe:
gemm_scalar.c llama a m5_reset_stats() al entrar al kernel y a m5_dump_stats()
al salir (src/common/bench.c), por lo que el PRIMER volcado es el de la ROI y el
segundo es el volcado final (inicialización + kernel + verificación). En N=16 el
bloque 0 tiene 35354 instrucciones confirmadas (~8.6 x N^3, sólo el kernel)
mientras que el bloque 1 tiene 81062 (~2.3x más). No cambiar el índice sin
revisar ese cociente.

Los archivos ``metrics/*.metrics`` permiten alternativas de nombres con ``|``,
el centinela ``@zero`` para contadores que gem5 omite cuando valen 0, y
expresiones derivadas ``@col1/col2`` (ver load_metrics_config).

Uso:
    python3 scripts/parse_stats.py results/e2 --metrics scripts/metrics/e2.metrics \
        --metadata-mode e2 > results/e2/e2.csv
    python3 scripts/parse_stats.py results/e2 --metrics scripts/metrics/e2.metrics \
        --metadata-mode e2 --plot --plot-dir results/e2/plots
    python3 scripts/parse_stats.py --check-deps

Instalación recomendada en Ubuntu 24.04 (PEP 668 bloquea pip del sistema):
    sudo apt update
    sudo apt install python3-pandas python3-matplotlib

Este archivo es el único punto de entrada; los módulos auxiliares (si se añaden)
deben registrar sus graficadores con :func:`register_plotter` (OCP).
"""

from __future__ import annotations

import argparse
import ast
import importlib
import operator
import os
import re
import sys
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional, Sequence, Tuple

# ---------------------------------------------------------------------------
# Constantes y tipos
# ---------------------------------------------------------------------------

EXIT_OK = 0
EXIT_ERROR = 1
EXIT_USAGE = 2
EXIT_NOT_IMPLEMENTED = 3
EXIT_DEPENDENCY = 4

METADATA_COLUMNS: Tuple[str, ...] = ("experiment", "label", "n", "roi_block")
# Esquema alternativo para E1 (columnas exigidas por la guía del experimento).
E1_METADATA_COLUMNS: Tuple[str, ...] = ("experiment", "config", "cpu_type", "N")
# Esquema de E2: una fila por combinación ancho × ROB × N.
E2_METADATA_COLUMNS: Tuple[str, ...] = ("experiment", "config", "width", "rob", "N")
# Esquema de E3: una fila por variante (scalar|sve) × VL × N. ``lanes`` = floats
# de 32 bits por registro SVE (VL/32); vacío en la variante escalar.
E3_METADATA_COLUMNS: Tuple[str, ...] = ("experiment", "config", "variant", "vl_bits", "lanes", "N")
# Esquema de E4: una fila por núcleos × N.
E4_METADATA_COLUMNS: Tuple[str, ...] = ("experiment", "config", "cores", "N")
# Columnas que E4 calcula ENTRE filas (contra 1 núcleo del mismo N).
E4_DERIVED_COLUMNS: Tuple[str, ...] = (
    "active_cores", "load_imbalance", "speedup", "efficiency",
    "serial_fraction_kf", "serial_fraction_amdahl",
)
E4_MAX_CORES = 8
# Columnas que E3 calcula ENTRE filas (contra el escalar del mismo N).
E3_DERIVED_COLUMNS: Tuple[str, ...] = (
    "speedup_cycles", "inst_reduction", "vector_efficiency",
)
SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_METRICS = SCRIPT_DIR / "metrics" / "common.metrics"

# ÚNICO lugar donde se mapea módulo Python -> paquete apt (no duplicar en Bash).
APT_PACKAGES: Dict[str, str] = {
    "pandas": "python3-pandas",
    "matplotlib": "python3-matplotlib",
}

# pandas se importa de forma diferida para que ``--help`` funcione sin la
# dependencia. Las funciones de datos reciben este módulo por variable global.
pd: Any = None

Plotter = Callable[["pd.DataFrame", Path, str], None]
PLOTTERS: Dict[str, List[Plotter]] = {}
DEFAULT_PLOTTERS: List[Plotter] = []

# Registro de patrones de etiqueta por experimento (OCP): E1 se mantiene en la
# interfaz --label-pattern; E2 registra aquí su propio patrón sin tocar E1/E5.
LABEL_PATTERN_REGISTRY: Dict[str, str] = {}


def register_label_pattern(experiment: str) -> Callable[[str], str]:
    """Registra un patrón de nombres de carpeta para un experimento."""

    def decorator(pattern: str) -> str:
        LABEL_PATTERN_REGISTRY[experiment] = pattern
        return pattern

    return decorator


E2_LABEL_PATTERN = register_label_pattern("e2")(
    r"w(?P<W>\d+)_rob(?P<ROB>\d+)_n(?P<N>\d+)"
)
E4_LABEL_PATTERN = register_label_pattern("e4")(
    r"c(?P<cores>\d+)_n(?P<N>\d+)"
)
E3_LABEL_PATTERN = register_label_pattern("e3")(
    r"(?P<variant>scalar|sve)(?:_vl(?P<VL>\d+))?_n(?P<N>\d+)"
)


class ParserError(Exception):
    """Error controlado con código de salida asociado."""

    def __init__(self, code: int, message: str) -> None:
        super().__init__(message)
        self.code = code
        self.message = message


class MissingDependencies(ParserError):
    """Error con el diagnóstico completo de dependencias faltantes."""

    def __init__(self, missing: Sequence[str]) -> None:
        self.missing = tuple(missing)
        super().__init__(EXIT_DEPENDENCY, format_dependencies_message(self.missing))


# ---------------------------------------------------------------------------
# Logging (siempre a STDERR)
# ---------------------------------------------------------------------------


def log_error(message: str) -> None:
    """Escribe un error en STDERR."""
    print(f"[ERROR] {message}", file=sys.stderr)


def log_warn(message: str) -> None:
    """Escribe un aviso en STDERR."""
    print(f"[WARN] {message}", file=sys.stderr)


def log_info(message: str) -> None:
    """Escribe información en STDERR."""
    print(f"[INFO] {message}", file=sys.stderr)


# ---------------------------------------------------------------------------
# Dependencias (diagnóstico único, siempre a STDERR)
# ---------------------------------------------------------------------------


def format_dependencies_message(missing: Sequence[str]) -> str:
    """Construye el mensaje completo con apt y venv para los módulos que falten."""
    modules = ", ".join(missing)
    packages = " ".join(APT_PACKAGES[name] for name in missing if name in APT_PACKAGES)
    return (
        f"[ERROR] Faltan dependencias de Python: {modules}\n\n"
        "Opción A (recomendada en Ubuntu/Debian), instalar con apt:\n"
        "    sudo apt update\n"
        f"    sudo apt install {packages}\n\n"
        "Opción B, entorno virtual (si no tienes sudo o quieres versiones fijas):\n"
        "    python3 -m venv .venv\n"
        "    source .venv/bin/activate\n"
        "    pip install -r scripts/requirements.txt\n"
        "    (luego ejecuta los scripts con el entorno activado, o usa "
        'PYTHON_BIN="$PWD/.venv/bin/python")\n\n'
        "No uses 'pip install' directo ni '--break-system-packages': Ubuntu 24.04 "
        "bloquea pip en el Python del sistema (PEP 668) y puede dañar el sistema.\n"
        'Más detalles: ver la sección "Instalación de dependencias" de '
        "docu_scripts.md\n"
    )


def check_dependencies() -> List[str]:
    """Intenta importar TODAS las dependencias y devuelve las que faltan."""
    global pd  # pylint: disable=global-statement
    missing: List[str] = []
    for module in APT_PACKAGES:
        try:
            imported = importlib.import_module(module)
        except ImportError:
            missing.append(module)
            continue
        if module == "pandas":
            pd = imported
    return missing


def require_dependencies() -> None:
    """Importa las dependencias o falla con el diagnóstico completo (código 4)."""
    missing = check_dependencies()
    if missing:
        raise MissingDependencies(missing)


# ---------------------------------------------------------------------------
# Extracción
# ---------------------------------------------------------------------------


def parse_args(argv: Optional[Sequence[str]] = None) -> argparse.Namespace:
    """Interpreta la línea de comandos del parser."""
    parser = argparse.ArgumentParser(
        prog="parse_stats.py",
        description="stats.txt (sólo ROI) -> CSV y gráficos; STDOUT = CSV puro.",
    )
    parser.add_argument(
        "results_dir",
        nargs="?",
        help="directorio de resultados (p.ej. results/e2; implícito con --check-deps)",
    )
    parser.add_argument(
        "--check-deps",
        action="store_true",
        help="sólo importa las dependencias; 0 si están todas, 4 si falta algo (no lee stats)",
    )
    parser.add_argument(
        "--metrics",
        default=None,
        help=f"archivo columna_csv=stat.gem5 (default: {DEFAULT_METRICS})",
    )
    parser.add_argument(
        "--roi-block",
        type=int,
        default=int(os.environ.get("ROI_BLOCK_INDEX", "0")),
        help="índice 0-based del bloque ROI (default: ROI_BLOCK_INDEX=0)",
    )
    parser.add_argument(
        "--label-pattern",
        default=os.environ.get("LABEL_PATTERN", ""),
        help="patrón del nombre de carpeta con marcadores {cpu} y {N} (p.ej. '{cpu}_n{N}')",
    )
    parser.add_argument(
        "--metadata-mode",
        choices=("legacy", "e1", "e2", "e3", "e4"),
        default=os.environ.get("METADATA_MODE", "legacy"),
        help="esquema de columnas de metadatos (legacy|e1|e2|e3|e4; default: legacy)",
    )
    parser.add_argument(
        "--no-header", action="store_true", help="no escribe la cabecera CSV"
    )
    parser.add_argument("--plot", action="store_true", help="genera gráficos además del CSV")
    parser.add_argument(
        "--plot-dir",
        default=None,
        help="directorio de gráficos (default: <results_dir>/plots)",
    )
    parser.add_argument(
        "--plot-format",
        choices=("png", "pdf", "svg"),
        default=os.environ.get("PLOT_FORMAT", "png"),
        help="formato de gráfico (default: PLOT_FORMAT=png)",
    )
    args = parser.parse_args(argv)
    if not args.check_deps and not args.results_dir:
        parser.error("falta results_dir (o usa --check-deps)")
    if args.roi_block < 0:
        parser.error("--roi-block debe ser >= 0")
    return args


def load_metrics_config(path: Path, explicit: bool) -> List[Tuple[str, str]]:
    """Carga pares ``(columna_csv, stat.gem5)`` desde un archivo .metrics."""
    if not path.is_file():
        if explicit:
            raise ParserError(EXIT_DEPENDENCY, f"archivo de métricas no encontrado: {path}")
        log_warn(f"archivo de métricas no encontrado: {path} (CSV sin columnas de métricas)")
        return []

    metrics: List[Tuple[str, str]] = []
    for raw_line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw_line.split("#", 1)[0].strip()
        if not line:
            continue
        if "=" not in line:
            log_warn(f"línea ignorada en {path}: {raw_line.strip()}")
            continue
        column, stat = line.split("=", 1)
        column, stat = column.strip(), stat.strip()
        if column and stat:
            metrics.append((column, stat))
    return metrics


def find_stats_files(root: Path) -> List[Path]:
    """Devuelve los ``stats.txt`` bajo ``root``, ordenados de forma estable."""
    if not root.is_dir():
        raise ParserError(EXIT_DEPENDENCY, f"directorio de resultados no encontrado: {root}")
    return sorted(root.rglob("stats.txt"))


def extract_roi_block(text: str, index: int) -> str:
    """Devuelve sólo el bloque ``index`` (0-based) de estadísticas de la ROI."""
    collected: List[str] = []
    block_index = -1
    inside = False
    for line in text.splitlines():
        if "Begin Simulation Statistics" in line:
            block_index += 1
            inside = block_index == index
            continue
        if "End Simulation Statistics" in line:
            inside = False
            continue
        if inside:
            collected.append(line)
    return "\n".join(collected)


def compile_label_pattern(pattern: str) -> Optional[re.Pattern[str]]:
    """Compila ``{cpu}_n{N}`` en una regex con grupos nombrados cpu y N."""
    if not pattern:
        return None
    placeholders = {"cpu": r"[A-Za-z0-9_]+", "N": r"\d+", "label": r".+"}
    parts: List[str] = []
    cursor = 0
    for token in re.finditer(r"\{(cpu|N|label)\}", pattern):
        name = token.group(1)
        parts.append(re.escape(pattern[cursor:token.start()]))
        parts.append(f"(?P<{name}>{placeholders[name]})")
        cursor = token.end()
    parts.append(re.escape(pattern[cursor:]))
    return re.compile("^" + "".join(parts) + "$")


def extract_metric(block: str, spec: str) -> str:
    """Devuelve el valor de una métrica dentro del bloque de la ROI.

    ``spec`` admite alternativas separadas por ``|`` (se usa la primera que
    aparezca), ``@zero`` como valor por defecto para contadores que gem5 omite
    cuando no se incrementan, y ``@expresion`` para métricas derivadas (las
    resuelve :func:`derive_metric` una vez extraídas las columnas básicas).
    Los valores ``nan``/``inf`` se ignoran con aviso y se prueba la alternativa
    siguiente.
    """
    if not block or not spec:
        return ""
    zero_fallback = False
    for raw in spec.split("|"):
        stat = raw.strip()
        if not stat:
            continue
        if stat == "@zero":
            zero_fallback = True
            continue
        if stat.startswith("@"):
            continue  # expresión derivada, resuelta en build_dataframe
        pattern = re.compile(rf"^\s*{re.escape(stat)}\s+(\S+)")
        for line in block.splitlines():
            match = pattern.match(line)
            if not match:
                continue
            value = match.group(1)
            if value.lower() in {"nan", "inf", "+inf", "-inf", "infinity", "-infinity"}:
                log_warn(f"stat '{stat}' con valor no finito '{value}'; se descarta")
                break
            return value
    return "0" if zero_fallback else ""


def derive_metric(spec: str, row: Dict[str, Any]) -> str:
    """Evalúa ``@col1/col2`` de forma segura (sólo aritmética y columnas)."""
    if not spec.startswith("@") or spec == "@zero":
        return ""
    try:
        tree = ast.parse(spec[1:], mode="eval")
    except SyntaxError as exc:
        log_warn(f"expresión derivada inválida '{spec}': {exc}")
        return ""

    operations = {
        ast.Add: operator.add,
        ast.Sub: operator.sub,
        ast.Mult: operator.mul,
        ast.Div: operator.truediv,
    }

    def evaluate(node: ast.AST) -> Optional[float]:
        if isinstance(node, ast.Expression):
            return evaluate(node.body)
        if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)):
            return float(node.value)
        if isinstance(node, ast.Name):
            raw = row.get(node.id, "")
            try:
                return None if raw in ("", None) else float(raw)
            except (TypeError, ValueError):
                return None
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, (ast.USub, ast.UAdd)):
            value = evaluate(node.operand)
            if value is None:
                return None
            return -value if isinstance(node.op, ast.USub) else value
        if isinstance(node, ast.BinOp) and isinstance(node.op, tuple(operations)):
            left, right = evaluate(node.left), evaluate(node.right)
            if left is None or right is None:
                return None
            if isinstance(node.op, ast.Div) and right == 0:
                return None
            return operations[type(node.op)](left, right)
        raise ValueError(f"nodo no soportado: {type(node).__name__}")

    try:
        value = evaluate(tree)
    except (TypeError, ValueError) as exc:
        log_warn(f"no se pudo derivar '{spec}': {exc}")
        return ""
    return "" if value is None else f"{value:.6f}"


def sanity_check_roi(row: Dict[str, Any], roi_block: int, mode: str) -> None:
    """Avisa si el bloque elegido no parece la ROI del kernel GEMM (~c*N^3)."""
    if mode != "e1":
        return
    n_raw, inst_raw = row.get("N", ""), row.get("instructions", "")
    try:
        n, inst = int(n_raw), float(inst_raw)
    except (TypeError, ValueError):
        return
    if n <= 0 or inst <= 0:
        return
    factor = inst / (n ** 3)
    if not 1.0 <= factor <= 30.0:
        log_warn(
            f"ROI sospechosa: bloque {roi_block} tiene {inst:.0f} instrucciones para "
            f"N={n} (factor {factor:.2f} x N^3); revisa --roi-block"
        )


def derive_metadata(
    stats_file: Path,
    label_pattern: Optional[re.Pattern[str]] = None,
    metadata_mode: str = "legacy",
) -> Dict[str, Any]:
    """Deriva metadatos de la ruta ``results/eN/<etiqueta>/stats.txt``."""
    label = stats_file.parent.name
    experiment = stats_file.parent.parent.name
    match = re.search(r"(?:^|_)n(\d+)$", label)
    if metadata_mode == "e1":
        found = label_pattern.match(label) if label_pattern else None
        if label_pattern and not found:
            log_warn(f"la etiqueta '{label}' no coincide con el patrón de E1; cpu_type vacío")
        groups = found.groupdict() if found else {}
        return {
            "experiment": experiment,
            "config": label,
            "cpu_type": groups.get("cpu", ""),
            "N": groups.get("N", match.group(1) if match else ""),
        }
    if metadata_mode == "e2":
        pattern = re.compile(LABEL_PATTERN_REGISTRY.get("e2", E2_LABEL_PATTERN))
        found = pattern.match(label)
        if not found:
            log_warn(f"la etiqueta '{label}' no coincide con el patrón registrado de E2")
        groups = found.groupdict() if found else {}
        return {
            "experiment": experiment,
            "config": label,
            "width": groups.get("W", ""),
            "rob": groups.get("ROB", ""),
            "N": groups.get("N", match.group(1) if match else ""),
        }
    if metadata_mode == "e4":
        pattern = re.compile("^" + LABEL_PATTERN_REGISTRY.get("e4", E4_LABEL_PATTERN) + "$")
        found = pattern.match(label)
        if not found:
            log_warn(f"la etiqueta '{label}' no coincide con el patrón registrado de E4")
        groups = found.groupdict() if found else {}
        return {
            "experiment": experiment,
            "config": label,
            "cores": groups.get("cores", ""),
            "N": groups.get("N", match.group(1) if match else ""),
        }
    if metadata_mode == "e3":
        pattern = re.compile(
            "^" + LABEL_PATTERN_REGISTRY.get("e3", E3_LABEL_PATTERN) + "$"
        )
        found = pattern.match(label)
        if not found:
            log_warn(f"la etiqueta '{label}' no coincide con el patrón registrado de E3")
        groups = found.groupdict() if found else {}
        vl = groups.get("VL") or ""
        return {
            "experiment": experiment,
            "config": label,
            "variant": groups.get("variant", ""),
            "vl_bits": vl,
            "lanes": str(int(vl) // 32) if vl else "",
            "N": groups.get("N", match.group(1) if match else ""),
        }
    return {
        "experiment": experiment,
        "label": label,
        "n": match.group(1) if match else "",
    }


def validate_e2_dataframe(dataframe: "pd.DataFrame", results_dir: Path) -> None:
    """Verificaciones de cordura de E2: falla con 1 si los datos no son fiables.

    Comprueba: columnas mínimas; ausencia de NaN/inf; IPC <= ancho; IPC*CPI ~ 1;
    instrucciones confirmadas constantes por N (< 0.1 %) y coherentes con el O3
    de E1 en results/e1/e1.csv (sólo lectura, cuando ese archivo existe).
    """
    if dataframe.empty:
        log_warn("E2: DataFrame vacío; se omiten las verificaciones de cordura")
        return
    required = (
        "config", "width", "rob", "N", "cycles", "instructions",
        "ipc", "cpi", "branch_lookups", "branch_mispredicts",
    )
    missing = [name for name in required if name not in dataframe.columns]
    if missing:
        raise ParserError(EXIT_ERROR, f"E2: faltan columnas obligatorias: {', '.join(missing)}")

    import numpy as np  # disponible con pandas; import diferido

    numeric = [
        column for column in dataframe.columns
        if column not in {"experiment", "config", "width", "rob", "N"}
    ]
    values = dataframe[numeric].apply(pd.to_numeric, errors="coerce")
    non_finite = [
        column for column in numeric
        if not bool(np.isfinite(values[column].to_numpy(dtype=float)).all())
    ]
    if non_finite:
        raise ParserError(
            EXIT_ERROR,
            f"E2: hay valores nan/inf (o no numéricos) en: {', '.join(non_finite)}",
        )

    bad_ipc = []
    bad_product = []
    for row in dataframe.to_dict("records"):
        ipc, width, cpi = float(row["ipc"]), int(row["width"]), float(row["cpi"])
        label = str(row["config"])
        if ipc > width + 1e-3:
            bad_ipc.append(f"{label}: IPC={ipc:.4f} > ancho={width}")
        if abs(ipc * cpi - 1.0) > 0.01:
            bad_product.append(f"{label}: IPC*CPI={ipc * cpi:.5f} != 1")
    if bad_ipc:
        raise ParserError(EXIT_ERROR, "E2: IPC superior al ancho -> " + "; ".join(bad_ipc))
    if bad_product:
        raise ParserError(EXIT_ERROR, "E2: IPC*CPI no es ~1 -> " + "; ".join(bad_product))

    for size, group in dataframe.groupby(dataframe["N"].astype(str), sort=True):
        insts = group["instructions"].astype(float)
        if len(insts) < 2:
            continue
        mean = float(insts.mean())
        if mean <= 0:
            raise ParserError(EXIT_ERROR, f"E2: N={size} con instrucciones confirmadas <= 0")
        spread = (float(insts.max()) - float(insts.min())) / mean
        if spread > 0.001:
            raise ParserError(
                EXIT_ERROR,
                f"E2: instrucciones de la ROI no constantes para N={size} "
                f"(variación {spread * 100:.3f}% > 0.1%)",
            )
        e1_csv = results_dir.parent / "e1" / "e1.csv"
        if e1_csv.is_file():
            e1 = pd.read_csv(e1_csv)
            if {"cpu_type", "N", "instructions"}.issubset(e1.columns):
                ref = e1[(e1["cpu_type"] == "o3") & (e1["N"].astype(str) == str(size))]
                if not ref.empty:
                    expected = float(ref.iloc[0]["instructions"])
                    delta = abs(mean - expected) / expected
                    if delta > 0.001:
                        raise ParserError(
                            EXIT_ERROR,
                            f"E2: N={size} difiere del O3 de E1: ROI E2={mean:.0f}, "
                            f"E1={expected:.0f} ({delta * 100:.3f}% > 0.1%)",
                        )
        else:
            log_warn(f"E2: no se encontró {e1_csv}; se omite la comparación con E1")


def add_e3_derived(dataframe: "pd.DataFrame") -> "pd.DataFrame":
    """Agrega speedup e índices respecto a la corrida escalar del mismo N.

    speedup_cycles    = ciclos(escalar, N) / ciclos(config)   (mismo reloj -> = tiempo)
    inst_reduction    = instrucciones(escalar, N) / instrucciones(config)
    vector_efficiency = speedup_cycles / lanes  (1.0 = ganancia ideal por carril)
    """
    work = dataframe.copy()
    for column in E3_DERIVED_COLUMNS:
        work[column] = ""
    if work.empty:
        return work
    cycles = pd.to_numeric(work["cycles"], errors="coerce")
    insts = pd.to_numeric(work["instructions"], errors="coerce")
    lanes = pd.to_numeric(work["lanes"], errors="coerce")
    for size in sorted(work["N"].astype(str).unique(), key=lambda v: int(v) if v.isdigit() else 0):
        in_size = work["N"].astype(str) == size
        base = work[in_size & (work["variant"] == "scalar")]
        if base.empty:
            log_warn(f"E3: falta la corrida escalar para N={size}; no se calcula speedup")
            continue
        base_cycles = float(cycles[base.index[0]])
        base_insts = float(insts[base.index[0]])
        for idx in work.index[in_size]:
            if cycles[idx] > 0:
                work.at[idx, "speedup_cycles"] = f"{base_cycles / float(cycles[idx]):.6f}"
            if insts[idx] > 0:
                work.at[idx, "inst_reduction"] = f"{base_insts / float(insts[idx]):.6f}"
            if lanes[idx] > 0 and cycles[idx] > 0:
                work.at[idx, "vector_efficiency"] = (
                    f"{base_cycles / float(cycles[idx]) / float(lanes[idx]):.6f}"
                )
    return work


def validate_e3_dataframe(dataframe: "pd.DataFrame", results_dir: Path) -> None:
    """Verificaciones de cordura de E3: falla con 1 si los datos no son fiables.

    Errores: columnas mínimas ausentes; ciclos/instrucciones no finitos o <= 0;
    IPC*CPI lejos de 1; VL fuera de 128..2048 o no múltiplo de 128; instrucciones
    del escalar distintas (> 0.1 %) a las de E2 (mismo binario gemm_scalar).
    Avisos: instrucciones que no bajan al subir VL; ciclos del escalar distintos
    a E2 w2_rob192 (sólo coinciden si E3 usa el mismo núcleo que esa corrida).
    """
    if dataframe.empty:
        log_warn("E3: DataFrame vacío; se omiten las verificaciones de cordura")
        return
    required = ("config", "variant", "vl_bits", "N", "cycles", "instructions", "ipc", "cpi")
    missing = [name for name in required if name not in dataframe.columns]
    if missing:
        raise ParserError(EXIT_ERROR, f"E3: faltan columnas obligatorias: {', '.join(missing)}")

    import numpy as np  # disponible con pandas; import diferido

    for column in ("cycles", "instructions", "ipc", "cpi"):
        values = pd.to_numeric(dataframe[column], errors="coerce").to_numpy(dtype=float)
        if not bool(np.isfinite(values).all()) or bool((values <= 0).any()):
            raise ParserError(EXIT_ERROR, f"E3: '{column}' tiene valores vacíos, nan/inf o <= 0")

    problems: List[str] = []
    for row in dataframe.to_dict("records"):
        label = str(row["config"])
        if row["variant"] not in ("scalar", "sve"):
            problems.append(f"{label}: variante desconocida '{row['variant']}'")
        if row["variant"] == "sve":
            vl = int(row["vl_bits"]) if str(row["vl_bits"]).isdigit() else 0
            if vl < 128 or vl > 2048 or vl % 128:
                problems.append(f"{label}: VL={row['vl_bits']} no es múltiplo de 128 en 128..2048")
        product = float(row["ipc"]) * float(row["cpi"])
        if abs(product - 1.0) > 0.01:
            problems.append(f"{label}: IPC*CPI={product:.5f} != 1")
    if problems:
        raise ParserError(EXIT_ERROR, "E3: " + "; ".join(problems))

    sve = dataframe[dataframe["variant"] == "sve"].copy()
    if not sve.empty:
        sve["_vl"] = sve["vl_bits"].astype(int)
        for size, group in sve.groupby(sve["N"].astype(str)):
            # Sólo VL cuyos carriles (VL/32) aún caben en una fila de N floats:
            # si VL/32 >= N la fila ya se hace en 1 vuelta y subir la VL no
            # puede reducir instrucciones (límite esperado, no un error).
            group = group[group["_vl"] // 32 < int(size)]
            ordered = group.sort_values("_vl")["instructions"].astype(float).tolist()
            if any(later >= earlier for earlier, later in zip(ordered, ordered[1:])):
                log_warn(
                    f"E3: N={size}: las instrucciones no bajan al subir VL "
                    f"({[int(v) for v in ordered]}); ¿se aplicó sve_vl_se?"
                )

    e2_csv = results_dir.parent / "e2" / "e2.csv"
    if not e2_csv.is_file():
        log_warn(f"E3: no se encontró {e2_csv}; se omite la comparación con E2")
        return
    e2 = pd.read_csv(e2_csv)
    if not {"width", "rob", "N", "instructions", "cycles"}.issubset(e2.columns):
        return
    scalar = dataframe[dataframe["variant"] == "scalar"]
    for row in scalar.to_dict("records"):
        ref = e2[e2["N"].astype(str) == str(row["N"])]
        if ref.empty:
            continue
        expected = float(ref.iloc[0]["instructions"])
        got = float(row["instructions"])
        if abs(got - expected) / expected > 0.001:
            raise ParserError(
                EXIT_ERROR,
                f"E3: {row['config']}: instrucciones del escalar ({got:.0f}) difieren de "
                f"E2 ({expected:.0f}) en más de 0.1 %: ¿se recompiló gemm_scalar?",
            )
        same_core = ref[(ref["width"].astype(int) == 2) & (ref["rob"].astype(int) == 192)]
        if not same_core.empty:
            e2_cycles = float(same_core.iloc[0]["cycles"])
            delta = abs(float(row["cycles"]) - e2_cycles) / e2_cycles
            if delta > 0.001:
                log_warn(
                    f"E3: {row['config']}: ciclos={float(row['cycles']):.0f} vs E2 w2_rob192="
                    f"{e2_cycles:.0f} ({delta * 100:.2f} %); normal sólo si E3_WIDTH != 2"
                )
            else:
                log_info(f"E3: {row['config']} reproduce E2 w2_rob192 (Δciclos {delta * 100:.3f} %)")


def e4_amdahl_fit(points: Sequence[Tuple[float, float]]) -> Optional[float]:
    """Fracción serial s que mejor ajusta 1/S = s + (1 - s)/p (mínimos cuadrados).

    Con x = 1/p la ley queda 1/S - x = s·(1 - x): regresión por el origen.
    Sólo usa p > 1; devuelve None si no hay puntos.
    """
    num = den = 0.0
    for cores, speedup in points:
        if cores <= 1 or speedup <= 0:
            continue
        x = 1.0 / cores
        num += (1.0 - x) * (1.0 / speedup - x)
        den += (1.0 - x) ** 2
    return num / den if den > 0 else None


def add_e4_derived(dataframe: "pd.DataFrame") -> "pd.DataFrame":
    """Agrega speedup, eficiencia y fracción serial respecto a 1 núcleo del mismo N.

    speedup            = cycles(1 núcleo) / cycles(k núcleos)   (cycles = cpu0, la ROI)
    efficiency         = speedup / k
    serial_fraction_kf = (1/S - 1/k) / (1 - 1/k)   (Karp–Flatt, una por k > 1)
    serial_fraction_amdahl = ajuste de Amdahl con todos los k > 1 del mismo N
    active_cores       = núcleos con > 1 % de las instrucciones de la ROI
    load_imbalance     = máx / media de instrucciones entre los núcleos activos
    """
    work = dataframe.copy()
    for column in E4_DERIVED_COLUMNS:
        work[column] = ""
    if work.empty:
        return work
    cycles = pd.to_numeric(work["cycles"], errors="coerce")
    cores = pd.to_numeric(work["cores"], errors="coerce")
    per_core = [f"insts_cpu{i}" for i in range(E4_MAX_CORES) if f"insts_cpu{i}" in work.columns]
    for idx in work.index:
        raw = [pd.to_numeric(work.at[idx, c], errors="coerce") for c in per_core]
        values = [0.0 if pd.isna(v) else float(v) for v in raw]
        total = sum(values)
        active = [v for v in values if total > 0 and v > 0.01 * total]
        work.at[idx, "active_cores"] = str(len(active))
        if active:
            work.at[idx, "load_imbalance"] = f"{max(active) / (sum(active) / len(active)):.6f}"
    for size in sorted(work["N"].astype(str).unique(), key=lambda v: int(v) if v.isdigit() else 0):
        in_size = work["N"].astype(str) == size
        base = work[in_size & (cores == 1)]
        if base.empty:
            log_warn(f"E4: falta la corrida de 1 núcleo para N={size}; no se calcula speedup")
            continue
        base_cycles = float(cycles[base.index[0]])
        points = []
        for idx in work.index[in_size]:
            k, c = float(cores[idx]), float(cycles[idx])
            if not (k > 0 and c > 0):
                continue
            speedup = base_cycles / c
            points.append((k, speedup))
            work.at[idx, "speedup"] = f"{speedup:.6f}"
            work.at[idx, "efficiency"] = f"{speedup / k:.6f}"
            if k > 1:
                work.at[idx, "serial_fraction_kf"] = f"{(1 / speedup - 1 / k) / (1 - 1 / k):.6f}"
        fit = e4_amdahl_fit(points)
        if fit is not None:
            for idx in work.index[in_size]:
                work.at[idx, "serial_fraction_amdahl"] = f"{fit:.6f}"
    return work


def validate_e4_dataframe(dataframe: "pd.DataFrame", results_dir: Path) -> None:
    """Verificaciones de cordura de E4: falla con 1 si los datos no son fiables.

    Errores: columnas mínimas; ciclos/instrucciones no finitos o <= 0; núcleos
    activos distintos de los simulados (un hilo no corrió o se amontonaron);
    relación sim_ticks/cycles distinta entre corridas (cycles no mide la ROI).
    Avisos: instrucciones totales que crecen > 5 % con los núcleos (spin de
    OpenMP); sobrecosto de OpenMP con 1 núcleo frente al escalar de E2.
    """
    if dataframe.empty:
        log_warn("E4: DataFrame vacío; se omiten las verificaciones de cordura")
        return
    required = ("config", "cores", "N", "cycles", "sim_ticks", "instructions", "active_cores")
    missing = [name for name in required if name not in dataframe.columns]
    if missing:
        raise ParserError(EXIT_ERROR, f"E4: faltan columnas obligatorias: {', '.join(missing)}")

    import numpy as np  # disponible con pandas; import diferido

    for column in ("cycles", "sim_ticks", "instructions"):
        values = pd.to_numeric(dataframe[column], errors="coerce").to_numpy(dtype=float)
        if not bool(np.isfinite(values).all()) or bool((values <= 0).any()):
            raise ParserError(EXIT_ERROR, f"E4: '{column}' tiene valores vacíos, nan/inf o <= 0")

    problems: List[str] = []
    ratios = []
    for row in dataframe.to_dict("records"):
        label, k = str(row["config"]), int(row["cores"])
        if not 1 <= k <= E4_MAX_CORES:
            problems.append(f"{label}: {k} núcleos fuera de 1..{E4_MAX_CORES}")
        if int(row["active_cores"]) != k:
            problems.append(
                f"{label}: {row['active_cores']} núcleos con trabajo en la ROI, se simularon {k} "
                "(¿OpenMP creó menos hilos?)"
            )
        ratios.append((label, float(row["sim_ticks"]) / float(row["cycles"])))
    reference = ratios[0][1]
    for label, ratio in ratios:
        if abs(ratio - reference) / reference > 0.001:
            problems.append(
                f"{label}: sim_ticks/cycles={ratio:.2f} != {reference:.2f}; "
                "cycles no mide la ROI completa"
            )
    if problems:
        raise ParserError(EXIT_ERROR, "E4: " + "; ".join(problems))

    for size, group in dataframe.groupby(dataframe["N"].astype(str)):
        ordered = group.assign(_k=group["cores"].astype(int)).sort_values("_k")
        insts = ordered["instructions"].astype(float).tolist()
        if insts and max(insts) > 1.05 * insts[0]:
            log_warn(
                f"E4: N={size}: las instrucciones totales crecen con los núcleos "
                f"({[int(v) for v in insts]}); probable espera activa de OpenMP"
            )

    e2_csv = results_dir.parent / "e2" / "e2.csv"
    if not e2_csv.is_file():
        log_warn(f"E4: no se encontró {e2_csv}; se omite la comparación con el escalar")
        return
    e2 = pd.read_csv(e2_csv)
    if not {"width", "rob", "N", "cycles"}.issubset(e2.columns):
        return
    one = dataframe[dataframe["cores"].astype(int) == 1]
    for row in one.to_dict("records"):
        ref = e2[(e2["N"].astype(str) == str(row["N"])) & (e2["width"].astype(int) == 2)
                 & (e2["rob"].astype(int) == 192)]
        if ref.empty:
            continue
        e2_cycles = float(ref.iloc[0]["cycles"])
        overhead = (float(row["cycles"]) - e2_cycles) / e2_cycles * 100
        log_info(
            f"E4: {row['config']}: gemm_omp con 1 hilo = {float(row['cycles']):.0f} ciclos vs "
            f"escalar E2 w2_rob192 = {e2_cycles:.0f} (sobrecosto OpenMP {overhead:+.2f} %)"
        )


# ---------------------------------------------------------------------------
# Construcción de datos
# ---------------------------------------------------------------------------


def build_dataframe(
    stats_files: Sequence[Path],
    metrics: Sequence[Tuple[str, str]],
    roi_block: int,
    label_pattern: Optional[re.Pattern[str]] = None,
    metadata_mode: str = "legacy",
) -> "pd.DataFrame":
    """Construye un DataFrame: una fila por corrida, metadatos + métricas."""
    if metadata_mode == "e1":
        metadata = E1_METADATA_COLUMNS
    elif metadata_mode == "e2":
        metadata = E2_METADATA_COLUMNS
    elif metadata_mode == "e3":
        metadata = E3_METADATA_COLUMNS
    elif metadata_mode == "e4":
        metadata = E4_METADATA_COLUMNS
    else:
        metadata = METADATA_COLUMNS
    columns = list(metadata) + [column for column, _ in metrics]
    rows: List[Dict[str, Any]] = []
    for stats_file in stats_files:
        row = derive_metadata(stats_file, label_pattern, metadata_mode)
        if metadata_mode != "e1":
            row["roi_block"] = roi_block
        text = stats_file.read_text(encoding="utf-8", errors="replace")
        block = extract_roi_block(text, roi_block)
        for column, spec in metrics:
            if spec.startswith("@"):
                continue  # expresión pura: se resuelve en el segundo bucle
            value = extract_metric(block, spec)
            if not value:
                expression = next(
                    (
                        alternative.strip()
                        for alternative in spec.split("|")
                        if alternative.strip().startswith("@")
                        and alternative.strip() != "@zero"
                    ),
                    None,
                )
                if expression:
                    value = derive_metric(expression, row)
            row[column] = value
        for column, spec in metrics:
            if spec.startswith("@"):
                row[column] = derive_metric(spec, row)
        sanity_check_roi(row, roi_block, metadata_mode)
        rows.append(row)
    return pd.DataFrame(rows, columns=columns)


def write_csv(dataframe: "pd.DataFrame", no_header: bool) -> None:
    """Escribe el CSV en STDOUT; es la única función que toca STDOUT."""
    dataframe.to_csv(sys.stdout, index=False, header=not no_header, lineterminator="\n")


# ---------------------------------------------------------------------------
# Graficado (registro extensible: OCP)
# ---------------------------------------------------------------------------


def register_plotter(experiment: str) -> Callable[[Plotter], Plotter]:
    """Registra un graficador para un experimento sin editar ``plot_results``."""

    def decorator(func: Plotter) -> Plotter:
        PLOTTERS.setdefault(experiment, []).append(func)
        return func

    return decorator


def register_default_plotter(func: Plotter) -> Plotter:
    """Registra un graficador genérico usado cuando el experimento no tiene propios."""
    DEFAULT_PLOTTERS.append(func)
    return func


def _matplotlib() -> Any:
    """Importa matplotlib con backend sin pantalla o falla con código 4."""
    try:
        import matplotlib

        matplotlib.use("Agg")
        import matplotlib.pyplot as pyplot
    except ImportError as exc:
        # Mismo diagnóstico único; no se duplica el mapeo a paquetes apt.
        raise MissingDependencies(["matplotlib"]) from exc
    return pyplot


@register_default_plotter
def plot_ipc_by_config(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Gráfico de barras: IPC por configuración (etiquetas legibles)."""
    if "ipc" not in dataframe.columns or dataframe.empty:
        log_warn("plot_ipc_by_config: no hay columna 'ipc' o no hay filas; se omite")
        return
    plt = _matplotlib()
    fig, ax = plt.subplots(figsize=(10, 5))
    ax.bar(dataframe["label"].astype(str), dataframe["ipc"].astype(float), label="IPC")
    ax.set_xlabel("Configuración (etiqueta)")
    ax.set_ylabel("IPC (instrucciones / ciclo)")
    ax.set_title("IPC por configuración (ROI)")
    ax.tick_params(axis="x", rotation=45)
    ax.legend(loc="best")
    fig.tight_layout()
    fig.savefig(plot_dir / f"ipc_by_config.{plot_format}")
    plt.close(fig)


@register_default_plotter
def plot_speedup(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Gráfico de barras: speedup por configuración."""
    if "speedup" not in dataframe.columns or dataframe.empty:
        log_warn("plot_speedup: no hay columna 'speedup' o no hay filas; se omite")
        return
    plt = _matplotlib()
    fig, ax = plt.subplots(figsize=(10, 5))
    ax.bar(dataframe["label"].astype(str), dataframe["speedup"].astype(float), label="Speedup")
    ax.set_xlabel("Configuración (etiqueta)")
    ax.set_ylabel("Speedup (veces)")
    ax.set_title("Speedup por configuración (ROI)")
    ax.tick_params(axis="x", rotation=45)
    ax.legend(loc="best")
    fig.tight_layout()
    fig.savefig(plot_dir / f"speedup.{plot_format}")
    plt.close(fig)


# --- Graficadores específicos de E1 (registro por experimento, OCP) ----------


def _grouped_bars(
    plot_dir: Path,
    plot_format: str,
    filename: str,
    xlabels: Sequence[str],
    series_values: Dict[str, Sequence[float]],
    ylabel: str,
    title: str,
    number_format: str = "{:.2f}",
) -> None:
    """Barras agrupadas con valores sobre cada barra, rejilla y leyenda."""
    import numpy as np  # disponible con matplotlib; import diferido

    plt = _matplotlib()
    count, width_groups = len(xlabels), len(series_values)
    width = 0.8 / width_groups
    positions = np.arange(count)
    fig, ax = plt.subplots(figsize=(max(9.0, 1.7 * count), 6.2))
    for index, (name, values) in enumerate(series_values.items()):
        offsets = positions + (index - (width_groups - 1) / 2) * width
        bars = ax.bar(offsets, np.nan_to_num(values, nan=0.0), width, label=name)
        for bar, value in zip(bars, values):
            if np.isnan(value):
                continue
            ax.text(
                bar.get_x() + bar.get_width() / 2,
                bar.get_height(),
                number_format.format(value),
                ha="center",
                va="bottom",
                fontsize=9,
            )
    ax.set_xticks(positions)
    ax.set_xticklabels(xlabels)
    ax.set_xlabel("CPU (1 núcleo)")
    ax.set_ylabel(ylabel)
    ax.set_title(title)
    ax.legend(loc="best")
    ax.grid(axis="y", alpha=0.3)
    fig.tight_layout()
    fig.savefig(plot_dir / filename, dpi=150)
    plt.close(fig)


def _e1_series_by_n(
    dataframe: "pd.DataFrame", column: str, scale: float = 1.0
) -> Tuple[List[str], Dict[str, List[float]]]:
    """Prepara {serie N: valores por CPU} a partir de las columnas de E1."""
    cpus = sorted(dataframe["cpu_type"].astype(str).unique())
    sizes = sorted(dataframe["N"].astype(str).unique(), key=int)
    series: Dict[str, List[float]] = {}
    for size in sizes:
        subset = dataframe[dataframe["N"].astype(str) == size].set_index("cpu_type")[column]
        series[f"N={size}"] = [
            float(subset[cpu]) * scale if cpu in subset.index else float("nan") for cpu in cpus
        ]
    return cpus, series


@register_plotter("e1")
def plot_ipc_by_cpu(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """IPC por CPU con una serie por tamaño N (gráfico obligatorio de E1)."""
    if any(column not in dataframe.columns for column in ("cpu_type", "N", "ipc")) or dataframe.empty:
        log_warn("plot_ipc_by_cpu: faltan columnas o filas; se omite")
        return
    cpus, series = _e1_series_by_n(dataframe, "ipc")
    _grouped_bars(
        plot_dir, plot_format, f"ipc_by_cpu.{plot_format}", cpus, series,
        "IPC (instrucciones / ciclo)", "IPC por CPU y tamaño de matriz (ROI)",
    )


@register_plotter("e1")
def plot_cycles_by_cpu(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Ciclos simulados de la ROI por CPU y tamaño N."""
    if any(column not in dataframe.columns for column in ("cpu_type", "N", "cycles")) or dataframe.empty:
        log_warn("plot_cycles_by_cpu: faltan columnas o filas; se omite")
        return
    cpus, series = _e1_series_by_n(dataframe, "cycles", scale=1e-6)
    _grouped_bars(
        plot_dir, plot_format, f"cycles_by_cpu.{plot_format}", cpus, series,
        "Ciclos simulados (millones)", "Ciclos de la ROI por CPU y tamaño de matriz",
    )


@register_plotter("e1")
def plot_miss_rates_by_cpu(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Tasas de fallo L1D y L2 por CPU y tamaño N."""
    needed = ("cpu_type", "N", "l1d_miss_rate", "l2_miss_rate")
    if any(column not in dataframe.columns for column in needed) or dataframe.empty:
        log_warn("plot_miss_rates_by_cpu: faltan columnas o filas; se omite")
        return
    ordered = sorted(
        dataframe.to_dict("records"),
        key=lambda row: (str(row["cpu_type"]), int(row["N"])),
    )
    labels = [f"{row['cpu_type']}\nN={row['N']}" for row in ordered]
    series = {
        "L1D": [float(row["l1d_miss_rate"]) * 100 for row in ordered],
        "L2": [float(row["l2_miss_rate"]) * 100 for row in ordered],
    }
    _grouped_bars(
        plot_dir, plot_format, f"miss_rates_by_cpu.{plot_format}", labels, series,
        "Tasa de fallo (%)", "Tasas de fallo L1D y L2 en la ROI",
    )


# --- Graficadores específicos de E2 (registro por experimento, OCP) ----------


def _e2_slices(dataframe: "pd.DataFrame") -> Tuple["pd.DataFrame", List[str], List[int], List[int]]:
    """Devuelve el DataFrame con columnas numéricas auxiliares y los ejes del barrido."""
    work = dataframe.copy()
    work["_w"] = work["width"].astype(int)
    work["_r"] = work["rob"].astype(int)
    work["_n"] = work["N"].astype(str)
    sizes = sorted(work["_n"].unique(), key=int)
    widths = sorted(work["_w"].unique())
    robs = sorted(work["_r"].unique())
    return work, sizes, widths, robs


def _e2_grouped_bars(
    axes: Any,
    labels: Sequence[str],
    series: Dict[str, Sequence[float]],
    ylabel: str,
    title: str,
    log_scale: bool = False,
    number_format: str = "{:.0f}",
) -> None:
    """Barras agrupadas con valores legibles para los gráficos de E2."""
    import numpy as np

    positions = np.arange(len(labels))
    width = 0.8 / max(1, len(series))
    for index, (name, values) in enumerate(series.items()):
        offsets = positions + (index - (len(series) - 1) / 2) * width
        bars = axes.bar(offsets, values, width, label=name)
        for bar, value in zip(bars, values):
            axes.text(
                bar.get_x() + bar.get_width() / 2,
                bar.get_height(),
                number_format.format(value),
                ha="center", va="bottom", fontsize=6.5, rotation=45,
            )
    axes.set_xticks(positions)
    axes.set_xticklabels(labels, rotation=60, ha="right", fontsize=7)
    axes.set_xlabel("Configuración (ancho/ROB)")
    axes.set_ylabel(ylabel)
    axes.set_title(title)
    axes.legend(loc="best", fontsize=8)
    axes.grid(axis="y", alpha=0.3)
    if log_scale:
        axes.set_yscale("symlog", linthresh=1)


@register_plotter("e2")
def plot_e2_ipc_vs_width(
    dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str
) -> None:
    """IPC vs. ancho: una línea por ROB y un panel por N."""
    if any(name not in dataframe.columns for name in ("N", "width", "rob", "ipc")) or dataframe.empty:
        log_warn("plot_e2_ipc_vs_width: faltan columnas o filas; se omite")
        return
    plt = _matplotlib()
    work, sizes, _, robs = _e2_slices(dataframe)
    fig, axes = plt.subplots(len(sizes), 1, figsize=(9.5, 4.4 * len(sizes)), squeeze=False)
    for ax, size in zip(axes[:, 0], sizes):
        subset = work[work["_n"] == size]
        for rob in robs:
            series = subset[subset["_r"] == rob].sort_values("_w")
            ax.plot(series["_w"], series["ipc"], marker="o", label=f"ROB={rob}")
            for row in series.to_dict("records"):
                ax.text(row["_w"], row["ipc"], f" {float(row['ipc']):.2f}", fontsize=8)
        ax.set_xticks(work["_w"].unique())
        ax.set_xlabel("Ancho de emisión/rename/issue/commit (instrucciones por ciclo)")
        ax.set_ylabel("IPC (instrucciones / ciclo)")
        ax.set_title(f"IPC vs. ancho — N={size} (ROI)")
        ax.grid(alpha=0.3)
        ax.legend(title="ROB entries", loc="best")
    fig.tight_layout()
    fig.savefig(plot_dir / f"ipc_vs_width.{plot_format}", dpi=150)
    plt.close(fig)


@register_plotter("e2")
def plot_e2_ipc_heatmap(
    dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str
) -> None:
    """Mapa de calor ancho × ROB del IPC, un panel por N."""
    if any(name not in dataframe.columns for name in ("N", "width", "rob", "ipc")) or dataframe.empty:
        log_warn("plot_e2_ipc_heatmap: faltan columnas o filas; se omite")
        return
    import numpy as np

    plt = _matplotlib()
    work, sizes, widths, robs = _e2_slices(dataframe)
    fig, axes = plt.subplots(1, len(sizes), figsize=(5.4 * len(sizes), 4.8), squeeze=False)
    for ax, size in zip(axes[0], sizes):
        matrix = np.full((len(robs), len(widths)), np.nan)
        subset = work[work["_n"] == size]
        for row in subset.to_dict("records"):
            matrix[robs.index(int(row["rob"])), widths.index(int(row["width"]))] = float(row["ipc"])
        image = ax.imshow(matrix, origin="lower", aspect="auto", cmap="viridis")
        ax.set_xticks(range(len(widths)))
        ax.set_xticklabels([str(width) for width in widths])
        ax.set_yticks(range(len(robs)))
        ax.set_yticklabels([str(rob) for rob in robs])
        for row_index in range(len(robs)):
            for col_index in range(len(widths)):
                value = matrix[row_index, col_index]
                if np.isfinite(value):
                    ax.text(col_index, row_index, f"{value:.2f}", ha="center", va="center",
                            color="white", fontsize=10)
        ax.set_xlabel("Ancho (instrucciones por ciclo)")
        ax.set_ylabel("ROB entries")
        ax.set_title(f"IPC ancho × ROB — N={size}")
        fig.colorbar(image, ax=ax, label="IPC (inst/ciclo)")
    fig.tight_layout()
    fig.savefig(plot_dir / f"ipc_heatmap.{plot_format}", dpi=150)
    plt.close(fig)


@register_plotter("e2")
def plot_e2_resource_stalls(
    dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str
) -> None:
    """Eventos de recurso lleno y ciclos de bloqueo (proxies de ocupación)."""
    needed = (
        "N", "width", "rob", "rob_full_events", "iq_full_events",
        "lq_full_events", "rename_block_cycles_proxy_pct",
        "decode_blocked_proxy_pct", "icache_stall_proxy_pct",
    )
    if any(name not in dataframe.columns for name in needed) or dataframe.empty:
        log_warn("plot_e2_resource_stalls: faltan columnas o filas; se omite")
        return
    plt = _matplotlib()
    work, sizes, _, _ = _e2_slices(dataframe)
    fig, axes = plt.subplots(len(sizes), 3, figsize=(19, 5.2 * len(sizes)), squeeze=False)
    for row_index, size in enumerate(sizes):
        subset = work[work["_n"] == size].sort_values(["_w", "_r"])
        labels = [f"w{int(r['_w'])}/r{int(r['_r'])}" for r in subset.to_dict("records")]
        _e2_grouped_bars(
            axes[row_index, 0], labels,
            {
                "ROB lleno": subset["rob_full_events"].astype(float).tolist(),
                "IQ lleno": subset["iq_full_events"].astype(float).tolist(),
                "LQ lleno": subset["lq_full_events"].astype(float).tolist(),
            },
            "Eventos (escala symlog)", f"Bloqueos por recurso lleno — N={size}",
            log_scale=True,
        )
        _e2_grouped_bars(
            axes[row_index, 1], labels,
            {"Rename bloqueado": subset["rename_block_cycles_proxy_pct"].astype(float).tolist()},
            "Ciclos bloqueados / ciclos ROI (%)",
            f"Proxy de presión en rename — N={size}",
            number_format="{:.2f}",
        )
        _e2_grouped_bars(
            axes[row_index, 2], labels,
            {
                "Decode bloqueado": subset["decode_blocked_proxy_pct"].astype(float).tolist(),
                "I-cache wait": subset["icache_stall_proxy_pct"].astype(float).tolist(),
            },
            "Ciclos / ciclos ROI (%)",
            f"Otros cuellos: decode e I-cache — N={size}",
            number_format="{:.1f}",
        )
    fig.tight_layout()
    fig.savefig(plot_dir / f"resource_stalls.{plot_format}", dpi=150)
    plt.close(fig)


@register_plotter("e2")
def plot_e2_branch_mispredicts(
    dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str
) -> None:
    """Fallos de predicción de saltos por configuración y N."""
    needed = ("N", "width", "rob", "branch_mispredicts", "branch_mispredict_rate")
    if any(name not in dataframe.columns for name in needed) or dataframe.empty:
        log_warn("plot_e2_branch_mispredicts: faltan columnas o filas; se omite")
        return
    plt = _matplotlib()
    work, sizes, _, _ = _e2_slices(dataframe)
    fig, axes = plt.subplots(len(sizes), 1, figsize=(11, 4.4 * len(sizes)), squeeze=False)
    for ax, size in zip(axes[:, 0], sizes):
        subset = work[work["_n"] == size].sort_values(["_w", "_r"])
        labels = [f"w{int(r['_w'])}\nrob{int(r['_r'])}" for r in subset.to_dict("records")]
        values = subset["branch_mispredicts"].astype(float).tolist()
        bars = ax.bar(labels, values, label="Fallos confirmados")
        for bar, row in zip(bars, subset.to_dict("records")):
            ax.text(bar.get_x() + bar.get_width() / 2, bar.get_height(),
                    f"{int(row['branch_mispredicts'])}\n({float(row['branch_mispredict_rate']) * 100:.2f}%)",
                    ha="center", va="bottom", fontsize=7)
        ax.set_xlabel("Configuración (ancho / ROB entries)")
        ax.set_ylabel("Fallos de predicción (cuenta)")
        ax.set_title(f"Fallos de predicción de saltos — N={size} (ROI)")
        ax.grid(axis="y", alpha=0.3)
        ax.legend(loc="best")
    fig.tight_layout()
    fig.savefig(plot_dir / f"branch_mispredicts.{plot_format}", dpi=150)
    plt.close(fig)


# --- Graficadores específicos de E3 (registro por experimento, OCP) ----------

# Paleta categórica de referencia (orden fijo, validada para daltonismo).
E3_SERIES_COLORS: Tuple[str, ...] = ("#2a78d6", "#eb6834", "#1baf7a", "#eda100")
E3_IDEAL_COLOR = "#8a8984"


def _e3_numeric(dataframe: "pd.DataFrame") -> Tuple["pd.DataFrame", List[str]]:
    """Copia con columnas numéricas auxiliares y la lista ordenada de N."""
    work = dataframe.copy()
    work["_n"] = work["N"].astype(str)
    work["_vl"] = pd.to_numeric(work["vl_bits"], errors="coerce")
    for column in ("cycles", "instructions", "speedup_cycles", "inst_reduction", "ipc"):
        if column in work.columns:
            work[column] = pd.to_numeric(work[column], errors="coerce")
    sizes = sorted(work["_n"].unique(), key=int)
    return work, sizes


def _e3_order(work: "pd.DataFrame") -> "pd.DataFrame":
    """Escalar primero y luego SVE por VL creciente."""
    return work.assign(_key=work["_vl"].fillna(0)).sort_values("_key")


@register_plotter("e3")
def plot_e3_speedup_vs_vl(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Speedup en ciclos y reducción de instrucciones vs. VL, con la ideal (VL/32)."""
    needed = ("N", "variant", "vl_bits", "speedup_cycles", "inst_reduction")
    if any(name not in dataframe.columns for name in needed) or dataframe.empty:
        log_warn("plot_e3_speedup_vs_vl: faltan columnas o filas; se omite")
        return
    plt = _matplotlib()
    work, sizes = _e3_numeric(dataframe)
    sve = work[(work["variant"] == "sve") & work["speedup_cycles"].notna()]
    if sve.empty:
        log_warn("plot_e3_speedup_vs_vl: no hay corridas SVE con speedup; se omite")
        return
    vls = sorted(int(v) for v in sve["_vl"].dropna().unique())
    fig, ax = plt.subplots(figsize=(8.5, 5.2))
    ax.plot(vls, [vl / 32 for vl in vls], linestyle=":", linewidth=2, color=E3_IDEAL_COLOR,
            label="Ideal: carriles = VL/32")
    for index, size in enumerate(sizes):
        color = E3_SERIES_COLORS[index % len(E3_SERIES_COLORS)]
        series = sve[sve["_n"] == size].sort_values("_vl")
        if series.empty:
            continue
        ax.plot(series["_vl"], series["speedup_cycles"], marker="o", markersize=7,
                linewidth=2, color=color, label=f"Speedup en ciclos, N={size}")
        ax.plot(series["_vl"], series["inst_reduction"], marker="s", markersize=6,
                linewidth=2, linestyle="--", color=color,
                label=f"Reducción de instrucciones, N={size}")
        last = series.iloc[-1]
        ax.annotate(f"{last['speedup_cycles']:.2f}×", (last["_vl"], last["speedup_cycles"]),
                    textcoords="offset points", xytext=(6, -4), fontsize=9)
    ax.set_xscale("log", base=2)
    ax.set_yscale("log", base=2)
    ax.set_xticks(vls)
    ax.set_xticklabels([str(v) for v in vls])
    ax.set_xlabel("Longitud vectorial SVE (bits)")
    ax.set_ylabel("Ganancia respecto al escalar (×, escala log₂)")
    ax.set_title("E3: ganancia de SVE frente al escalar vs. VL (ROI, O3)")
    top = max([vls[-1] / 32] + sve["inst_reduction"].dropna().tolist())
    ax.set_yticks([2 ** k for k in range(0, 12) if 2 ** k <= top * 1.5])
    ax.yaxis.set_major_formatter(plt.FuncFormatter(lambda v, _: f"{v:g}"))
    ax.yaxis.set_minor_formatter(plt.NullFormatter())
    ax.grid(alpha=0.25, which="both")
    ax.legend(loc="upper left", fontsize=8)
    fig.tight_layout()
    fig.savefig(plot_dir / f"speedup_vs_vl.{plot_format}", dpi=150)
    plt.close(fig)


@register_plotter("e3")
def plot_e3_cycles_by_config(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Ciclos de la ROI por configuración, un panel por N (escala log)."""
    if any(name not in dataframe.columns for name in ("N", "config", "cycles")) or dataframe.empty:
        log_warn("plot_e3_cycles_by_config: faltan columnas o filas; se omite")
        return
    plt = _matplotlib()
    work, sizes = _e3_numeric(dataframe)
    fig, axes = plt.subplots(1, len(sizes), figsize=(5.2 * len(sizes), 4.6), squeeze=False)
    for ax, size in zip(axes[0], sizes):
        subset = _e3_order(work[work["_n"] == size])
        labels = ["escalar" if v == "scalar" else f"VL {int(vl)}"
                  for v, vl in zip(subset["variant"], subset["_vl"].fillna(0))]
        colors = [E3_IDEAL_COLOR if v == "scalar" else E3_SERIES_COLORS[0] for v in subset["variant"]]
        bars = ax.bar(labels, subset["cycles"], color=colors, width=0.7, edgecolor="white", linewidth=2)
        for bar, value in zip(bars, subset["cycles"]):
            ax.text(bar.get_x() + bar.get_width() / 2, bar.get_height(), f"{value / 1e6:.2f} M",
                    ha="center", va="bottom", fontsize=8)
        ax.set_yscale("log")
        ax.set_ylabel("Ciclos de la ROI (escala log)")
        ax.set_title(f"N={size}")
        ax.grid(axis="y", alpha=0.25)
        ax.tick_params(axis="x", rotation=30)
    fig.suptitle("E3: ciclos del GEMM, escalar vs. SVE")
    fig.tight_layout()
    fig.savefig(plot_dir / f"cycles_by_config.{plot_format}", dpi=150)
    plt.close(fig)


@register_plotter("e3")
def plot_e3_instruction_mix(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Instrucciones confirmadas por clase (FP escalar, FMA SIMD, memoria, resto)."""
    groups = {
        "FP escalar (fmul+fadd)": ("float_add", "float_mult"),
        "FMA vectorial (fmad)": ("simd_float_fma",),
        "Cargas/almacenamientos": (
            "mem_read", "mem_write", "float_mem_read", "float_mem_write",
            "simd_load", "simd_mask_load", "simd_store", "simd_mask_store",
        ),
    }
    needed = {"N", "config", "instructions"} | {c for cols in groups.values() for c in cols}
    if any(name not in dataframe.columns for name in needed) or dataframe.empty:
        log_warn("plot_e3_instruction_mix: faltan columnas o filas; se omite")
        return
    plt = _matplotlib()
    work, sizes = _e3_numeric(dataframe)
    for cols in groups.values():
        for column in cols:
            work[column] = pd.to_numeric(work[column], errors="coerce").fillna(0)
    fig, axes = plt.subplots(1, len(sizes), figsize=(5.2 * len(sizes), 4.8), squeeze=False)
    for ax, size in zip(axes[0], sizes):
        subset = _e3_order(work[work["_n"] == size])
        labels = ["escalar" if v == "scalar" else f"VL {int(vl)}"
                  for v, vl in zip(subset["variant"], subset["_vl"].fillna(0))]
        bottom = [0.0] * len(subset)
        accounted = [0.0] * len(subset)
        stacks = []
        for name, cols in groups.items():
            values = subset[list(cols)].sum(axis=1).tolist()
            stacks.append((name, values))
            accounted = [a + v for a, v in zip(accounted, values)]
        stacks.append(("Resto (enteras, control)",
                       [max(0.0, t - a) for t, a in zip(subset["instructions"], accounted)]))
        for index, (name, values) in enumerate(stacks):
            ax.bar(labels, [v / 1e6 for v in values], bottom=[b / 1e6 for b in bottom],
                   color=E3_SERIES_COLORS[index], label=name, width=0.7,
                   edgecolor="white", linewidth=2)
            bottom = [b + v for b, v in zip(bottom, values)]
        ax.set_ylabel("Instrucciones confirmadas (millones)")
        ax.set_title(f"N={size}")
        ax.grid(axis="y", alpha=0.25)
        ax.tick_params(axis="x", rotation=30)
    axes[0][-1].legend(loc="upper right", fontsize=8)
    fig.suptitle("E3: mezcla de instrucciones de la ROI")
    fig.tight_layout()
    fig.savefig(plot_dir / f"instruction_mix.{plot_format}", dpi=150)
    plt.close(fig)


# --- Graficadores específicos de E4 ------------------------------------------


def _e4_numeric(dataframe: "pd.DataFrame") -> Tuple["pd.DataFrame", List[str]]:
    """Copia con columnas numéricas y la lista ordenada de N."""
    work = dataframe.copy()
    work["_n"] = work["N"].astype(str)
    work["_k"] = pd.to_numeric(work["cores"], errors="coerce")
    for column in ("speedup", "efficiency", "serial_fraction_kf", "serial_fraction_amdahl",
                   "l2_misses", "l2_miss_rate", "cycles"):
        if column in work.columns:
            work[column] = pd.to_numeric(work[column], errors="coerce")
    sizes = sorted(work["_n"].unique(), key=int)
    return work.sort_values("_k"), sizes


@register_plotter("e4")
def plot_e4_speedup(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Speedup medido vs. núcleos, con la ideal y la curva de Amdahl ajustada."""
    if any(c not in dataframe.columns for c in ("cores", "N", "speedup")) or dataframe.empty:
        log_warn("plot_e4_speedup: faltan columnas o filas; se omite")
        return
    plt = _matplotlib()
    work, sizes = _e4_numeric(dataframe)
    work = work[work["speedup"].notna()]
    if work.empty:
        log_warn("plot_e4_speedup: no hay speedup calculado (¿falta 1 núcleo?); se omite")
        return
    ks = sorted(int(k) for k in work["_k"].unique())
    dense = [1 + i * (ks[-1] - 1) / 100 for i in range(101)]
    fig, ax = plt.subplots(figsize=(8.5, 5.2))
    ax.plot(ks, ks, linestyle=":", linewidth=2, color=E3_IDEAL_COLOR, label="Ideal (lineal)")
    for index, size in enumerate(sizes):
        color = E3_SERIES_COLORS[index % len(E3_SERIES_COLORS)]
        series = work[work["_n"] == size]
        ax.plot(series["_k"], series["speedup"], marker="o", markersize=7, linewidth=2,
                color=color, label=f"Medido, N={size}")
        fit = series["serial_fraction_amdahl"].dropna()
        if not fit.empty:
            f = float(fit.iloc[0])
            ax.plot(dense, [1 / (f + (1 - f) / p) for p in dense], linestyle="--",
                    linewidth=1.5, color=color, label=f"Amdahl ajustado, N={size} (serial {f * 100:.1f} %)")
        last = series.iloc[-1]
        ax.annotate(f"{last['speedup']:.2f}×", (last["_k"], last["speedup"]),
                    textcoords="offset points", xytext=(8, 6 - 14 * index), fontsize=9)
    ax.set_xticks(ks)
    ax.set_xlabel("Núcleos O3 (= hilos)")
    ax.set_ylabel("Speedup respecto a 1 núcleo (×)")
    ax.set_title("E4: speedup del GEMM paralelo (ROI, O3 ancho 2)")
    ax.grid(alpha=0.25)
    ax.legend(loc="upper left", fontsize=8)
    fig.tight_layout()
    fig.savefig(plot_dir / f"speedup_vs_cores.{plot_format}", dpi=150)
    plt.close(fig)


@register_plotter("e4")
def plot_e4_efficiency(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Eficiencia y fracción serial de Karp–Flatt por número de núcleos (dos paneles)."""
    if any(c not in dataframe.columns for c in ("cores", "N", "efficiency", "serial_fraction_kf")):
        log_warn("plot_e4_efficiency: faltan columnas; se omite")
        return
    plt = _matplotlib()
    work, sizes = _e4_numeric(dataframe)
    ks = sorted(int(k) for k in work["_k"].dropna().unique())
    width = 0.8 / max(1, len(sizes))
    fig, (left, right) = plt.subplots(1, 2, figsize=(11, 4.6))
    for index, size in enumerate(sizes):
        color = E3_SERIES_COLORS[index % len(E3_SERIES_COLORS)]
        series = work[work["_n"] == size].set_index("_k")
        xs = [i + (index - (len(sizes) - 1) / 2) * width for i in range(len(ks))]
        eff = [float(series["efficiency"].get(k, float("nan"))) * 100 for k in ks]
        left.bar(xs, eff, width=width, color=color, label=f"N={size}", edgecolor="white", linewidth=2)
        for x, v in zip(xs, eff):
            if v == v:
                left.text(x, v, f"{v:.0f}", ha="center", va="bottom", fontsize=8)
        kf_ks = [k for k in ks if k > 1]
        kf = [float(series["serial_fraction_kf"].get(k, float("nan"))) * 100 for k in kf_ks]
        right.plot(kf_ks, kf, marker="o", markersize=7, linewidth=2, color=color, label=f"N={size}")
    left.axhline(100, linestyle=":", color=E3_IDEAL_COLOR, linewidth=1.5)
    left.set_xticks(range(len(ks)))
    left.set_xticklabels([str(k) for k in ks])
    left.set_xlabel("Núcleos")
    left.set_ylabel("Eficiencia = speedup / núcleos (%)")
    left.set_title("Eficiencia")
    left.grid(axis="y", alpha=0.25)
    left.set_ylim(0, 118)
    left.legend(fontsize=8, loc="upper right", ncol=len(sizes))
    right.set_xticks([k for k in ks if k > 1])
    right.set_xlabel("Núcleos")
    right.set_ylabel("Fracción serial estimada (%)")
    right.set_title("Fracción serial (Karp–Flatt)")
    right.set_ylim(bottom=0)
    right.grid(alpha=0.25)
    right.legend(fontsize=8)
    fig.suptitle("E4: eficiencia y fracción serial")
    fig.tight_layout()
    fig.savefig(plot_dir / f"efficiency_serial_fraction.{plot_format}", dpi=150)
    plt.close(fig)


@register_plotter("e4")
def plot_e4_l2_misses(dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str) -> None:
    """Fallos absolutos de la L2 compartida por número de núcleos, un panel por N."""
    if any(c not in dataframe.columns for c in ("cores", "N", "l2_misses")) or dataframe.empty:
        log_warn("plot_e4_l2_misses: faltan columnas o filas; se omite")
        return
    plt = _matplotlib()
    work, sizes = _e4_numeric(dataframe)
    fig, axes = plt.subplots(1, len(sizes), figsize=(5.2 * len(sizes), 4.4), squeeze=False)
    for ax, size in zip(axes[0], sizes):
        series = work[work["_n"] == size]
        labels = [str(int(k)) for k in series["_k"]]
        bars = ax.bar(labels, series["l2_misses"], color=E3_SERIES_COLORS[0], width=0.6,
                      edgecolor="white", linewidth=2)
        for bar, value in zip(bars, series["l2_misses"]):
            ax.text(bar.get_x() + bar.get_width() / 2, bar.get_height(), f"{value:,.0f}",
                    ha="center", va="bottom", fontsize=8)
        ax.set_xlabel("Núcleos")
        ax.set_ylabel("Fallos de L2 en la ROI")
        ax.set_title(f"N={size}")
        ax.grid(axis="y", alpha=0.25)
    fig.suptitle("E4: fallos de la L2 compartida")
    fig.tight_layout()
    fig.savefig(plot_dir / f"l2_misses.{plot_format}", dpi=150)
    plt.close(fig)


def plot_results(
    dataframe: "pd.DataFrame", plot_dir: Path, plot_format: str, experiment: str
) -> None:
    """Crea el directorio y ejecuta los graficadores registrados para ``experiment``."""
    plot_dir.mkdir(parents=True, exist_ok=True)
    plotters = PLOTTERS.get(experiment, DEFAULT_PLOTTERS)
    log_info(f"graficando {experiment}: {len(plotters)} graficador(es) -> {plot_dir}")
    for plotter in plotters:
        plotter(dataframe, plot_dir, plot_format)


# ---------------------------------------------------------------------------
# Punto de entrada
# ---------------------------------------------------------------------------


def main(argv: Optional[Sequence[str]] = None) -> int:
    """Orquesta extracción -> DataFrame -> CSV -> gráficos."""
    args = parse_args(argv)
    try:
        if args.check_deps:
            missing = check_dependencies()
            if missing:
                raise MissingDependencies(missing)
            log_info("dependencias de Python OK (pandas, matplotlib)")
            return EXIT_OK

        # Primero la ruta: así un directorio inexistente se reporta con su propio error.
        root = Path(args.results_dir)
        stats_files = find_stats_files(root)
        require_dependencies()
        metrics_path = Path(
            args.metrics or os.environ.get("METRICS_FILE", str(DEFAULT_METRICS))
        )
        metrics = load_metrics_config(metrics_path, explicit=args.metrics is not None)
        if not stats_files:
            log_warn(f"no se encontraron stats.txt en: {root}")

        dataframe = build_dataframe(
            stats_files,
            metrics,
            args.roi_block,
            compile_label_pattern(args.label_pattern),
            args.metadata_mode,
        )
        if args.metadata_mode == "e2":
            validate_e2_dataframe(dataframe, root)
        if args.metadata_mode == "e3":
            dataframe = add_e3_derived(dataframe)
            validate_e3_dataframe(dataframe, root)
        if args.metadata_mode == "e4":
            dataframe = add_e4_derived(dataframe)
            validate_e4_dataframe(dataframe, root)
        write_csv(dataframe, args.no_header)

        if args.plot:
            plot_dir = Path(args.plot_dir) if args.plot_dir else root / "plots"
            plot_results(dataframe, plot_dir, args.plot_format, root.name)
    except MissingDependencies as exc:
        # exc.message ya incluye el prefijo [ERROR] y el bloque completo.
        print(exc.message, file=sys.stderr, end="")
        return exc.code
    except ParserError as exc:
        log_error(exc.message)
        return exc.code
    except Exception as exc:  # pragma: no cover - red de seguridad
        log_error(f"error inesperado: {exc}")
        return EXIT_ERROR
    return EXIT_OK


if __name__ == "__main__":
    sys.exit(main())
