#!/usr/bin/env python3
"""Extrae métricas de los ``stats.txt`` de gem5 y genera CSV y gráficos.

Contrato de salida: STDOUT contiene SOLAMENTE el CSV; todo logging va a STDERR.

REQUISITO CLAVE: sólo se parsea el bloque de estadísticas de la ROI, nunca el
volcado de inicialización ni el final. gem5 escribe varios bloques entre
``---------- Begin Simulation Statistics ----------`` y
``---------- End Simulation Statistics ----------``; el índice del bloque ROI es
configurable con ``ROI_BLOCK_INDEX`` / ``--roi-block`` (0-based).

TODO: verificar el índice contra un ``stats.txt`` real de la versión instalada
(v26.0.0.0-2-ge97d8fbfbe). En ``results/ev12/*/stats.txt`` hay dos bloques y el
índice 0 parece ser la ROI, pero depende de dónde se llamen ``m5_reset_stats`` y
``m5_dump_stats`` y de la versión de gem5.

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
import importlib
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


def extract_metric(block: str, stat: str) -> str:
    """Devuelve el valor de ``stat`` dentro del bloque de la ROI.

    TODO: buscar ``^\\s*<stat>\\s+<valor>`` en ``block`` y devolver ``<valor>``.
    Los nombres exactos cambian entre versiones de gem5; verificar antes de
    activar columnas en ``metrics/common.metrics``.
    """
    if not block or not stat:
        return ""
    return ""


def derive_metadata(stats_file: Path) -> Dict[str, Any]:
    """Deriva metadatos de la ruta ``results/eN/<etiqueta>/stats.txt``."""
    label = stats_file.parent.name
    experiment = stats_file.parent.parent.name
    # TODO: derivar N de forma robusta (etiqueta _n64 y/o config.ini).
    match = re.search(r"(?:^|_)n(\d+)$", label)
    return {
        "experiment": experiment,
        "label": label,
        "n": match.group(1) if match else "",
    }


# ---------------------------------------------------------------------------
# Construcción de datos
# ---------------------------------------------------------------------------


def build_dataframe(
    stats_files: Sequence[Path], metrics: Sequence[Tuple[str, str]], roi_block: int
) -> "pd.DataFrame":
    """Construye un DataFrame: una fila por corrida, metadatos + métricas."""
    columns = list(METADATA_COLUMNS) + [column for column, _ in metrics]
    rows: List[Dict[str, Any]] = []
    for stats_file in stats_files:
        row = derive_metadata(stats_file)
        row["roi_block"] = roi_block
        block = extract_roi_block(stats_file.read_text(encoding="utf-8", errors="replace"), roi_block)
        for column, stat in metrics:
            row[column] = extract_metric(block, stat)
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

        dataframe = build_dataframe(stats_files, metrics, args.roi_block)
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
