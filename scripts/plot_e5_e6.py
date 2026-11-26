#!/usr/bin/env python3
"""Grafica los CSV de E5 y E6 sin ejecutar gem5."""

import argparse
import csv
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

PROTOCOLS = (
    ("MESI_Two_Level", "MESI", "#225ea8"),
    ("MOESI_CMP_directory", "MOESI", "#d95f0e"),
)


def plot_e5(rows):
    metrics = (
        ("mensajes_contabilizados_red_ruby", "Mensajes en la red Ruby", True),
        ("invalidaciones_l1_desde_estado_estable", "Invalidaciones L1 (estados estables)", True),
        ("latencia_media_fallo_ruby_ciclos", "Latencia media de fallo (ciclos)", False),
    )
    cores = (2, 4, 8)
    timings = {
        (row["protocolo"], row["relleno"], int(row["nucleos"])): row
        for row in rows if row["benchmark"] == "false_sharing"
    }
    fig, axes = plt.subplots(2, 3, figsize=(12, 6.4), sharey="col",
                             layout="constrained")
    for row_index, (protocol, name, _) in enumerate(PROTOCOLS):
        for col, (key, title, log_scale) in enumerate(metrics):
            ax = axes[row_index, col]
            for padding, shift, color in (("nopad", -0.19, "#225ea8"),
                                          ("pad", 0.19, "#33a887")):
                values = [float(timings[protocol, padding, c][key]) for c in cores]
                positions = [i + shift for i in range(len(cores))]
                ax.bar(positions, values, width=0.35, label="Sin relleno" if padding == "nopad" else "Con relleno",
                       color=color)
            if log_scale:
                ax.set_yscale("symlog", linthresh=1)
            ax.set_xticks(range(len(cores)), cores)
            ax.set_title(f"{name} · {title}", fontsize=9)
            if row_index == 1:
                ax.set_xlabel("Núcleos")
            ax.grid(axis="y", alpha=0.22)
    axes[0, 2].legend(loc="upper left")
    fig.suptitle("E5 · Falso compartido con y sin relleno")
    return fig


def plot_e6(rows):
    sizes = {int(row["n"]) for row in rows}
    if len(sizes) != 1:
        raise ValueError("El CSV de E6 debe contener un solo tamaño de matriz")
    n = sizes.pop()
    metrics = (
        ("tiempo_simulado_ms", "Tiempo simulado (ms)", min),
        ("gflops_por_costo", "GFLOP/s por unidad de costo", max),
    )
    fig, axes = plt.subplots(1, 2, figsize=(10, 4), layout="constrained")
    for ax, (key, title, choose) in zip(axes, metrics):
        for index, (protocol, name, color) in enumerate(PROTOCOLS):
            group = [row for row in rows if row["protocolo"] == protocol]
            ax.scatter([float(row["costo"]) for row in group],
                       [float(row[key]) for row in group], label=name,
                       edgecolors=color, facecolors=color if index == 0 else "none",
                       marker="o", s=58 + index * 55, zorder=3)
        best = choose(rows, key=lambda row: float(row[key]))
        ax.scatter(float(best["costo"]), float(best[key]), marker="*",
                   color="black", s=100, label="Mejor con costo ≤ 32", zorder=4)
        within_budget = [row for row in rows if float(row["costo"]) <= 16]
        if within_budget:
            best_16 = choose(within_budget, key=lambda row: float(row[key]))
            if best_16 != best:
                ax.scatter(float(best_16["costo"]), float(best_16[key]),
                           marker="D", color="black", s=48,
                           label="Mejor con costo ≤ 16", zorder=4)
        ax.axvline(16, color="gray", linestyle="--", label="Presupuesto 16")
        ax.set(xlabel="Costo (unidades)", ylabel=title)
        ax.grid(alpha=0.22)
    axes[0].legend(fontsize=8)
    fig.suptitle(f"E6 · Rendimiento de GEMM con N = {n}")
    return fig


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("experiment", choices=("e5", "e6"))
    parser.add_argument("csv_file", type=Path)
    parser.add_argument("output_dir", type=Path)
    parser.add_argument("--format", choices=("png", "pdf", "svg"), default="png")
    args = parser.parse_args()

    try:
        with args.csv_file.open(encoding="utf-8", newline="") as stream:
            rows = list(csv.DictReader(stream))
        if args.experiment == "e5":
            fig, name = plot_e5(rows), "e5_falso_compartido"
        else:
            fig, name = plot_e6(rows), "e6_costo_rendimiento"
        args.output_dir.mkdir(parents=True, exist_ok=True)
        output = args.output_dir / f"{name}.{args.format}"
        fig.savefig(output, dpi=180)
        plt.close(fig)
        print(output)
    except (OSError, KeyError, ValueError) as error:
        parser.exit(1, f"Error al graficar {args.csv_file}: {error}\n")


if __name__ == "__main__":
    main()
