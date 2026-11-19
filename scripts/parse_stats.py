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
    python3 scripts/parse_stats.py results/e2 > results/e2/e2.csv
    python3 scripts/parse_stats.py results/e2 --plot --plot-dir results/e2/plots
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
        choices=("legacy", "e1"),
        default=os.environ.get("METADATA_MODE", "legacy"),
        help="esquema de columnas de metadatos (default: legacy)",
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
    return {
        "experiment": experiment,
        "label": label,
        "n": match.group(1) if match else "",
    }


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
    metadata = E1_METADATA_COLUMNS if metadata_mode == "e1" else METADATA_COLUMNS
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
