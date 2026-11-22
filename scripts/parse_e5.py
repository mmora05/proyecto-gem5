#!/usr/bin/env python3
"""Consolida la región de interés de las 18 corridas de E5."""

import argparse
import csv
import os
import sys
from itertools import product
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROTOCOLS = ("MESI_Two_Level", "MOESI_CMP_directory")
CORES = (2, 4, 8)
CASES = ("nopad", "pad", "gemm_n128")

L1 = "system.ruby.L1Cache_Controller."
NETWORK = "system.ruby.network.msg_count."
LATENCY = "system.ruby.m_missLatencyHistSeqr"

TRANSITIONS = {
    "MESI_Two_Level": (
        ("S.Inv", "E.Inv", "M.Inv"),
        ("E.Fwd_GETX", "M.Fwd_GETX"),
        (),
    ),
    "MOESI_CMP_directory": (
        ("S.Inv",),
        ("O.Fwd_GETX", "M.Fwd_GETX", "MM.Fwd_GETX"),
        ("MM.Fwd_GETS",),
    ),
}

HEADER = (
    "protocolo", "benchmark", "nucleos", "relleno", "n_matriz",
    "iteraciones_por_hilo", "ticks_roi", "tiempo_roi_us",
    "mensajes_contabilizados_red_ruby", "latencia_media_fallo_ruby_ciclos",
    "muestras_latencia_fallo_ruby", "invalidaciones_l1_desde_estado_estable",
    "invalidaciones_l1_por_inv", "invalidaciones_l1_por_fwd_getx",
    "invalidaciones_l1_por_fwd_gets", "ruta_stats",
)


def read_roi(path):
    text = path.read_text(encoding="utf-8")
    start = "Begin Simulation Statistics"
    end = "End Simulation Statistics"
    if text.count(start) != 2 or text.count(end) != 2:
        raise ValueError("se esperaban los bloques completos de la ROI y del cierre")

    block = text.split(start, 1)[1].split(end, 1)[0]
    values = {}
    for line in block.splitlines():
        fields = line.split()
        if len(fields) >= 2 and fields[1] != "|":
            values[fields[0]] = fields[1]
    return values


def make_row(runs_dir, protocol, cores, case):
    path = runs_dir / f"{protocol}_{case}_c{cores}" / "stats.txt"
    try:
        values = read_roi(path)
        ticks = int(values["simTicks"])
        frequency = int(values["simFreq"])
        traffic = [
            int(value) for name, value in values.items()
            if name.startswith(NETWORK)
        ]
        if not traffic:
            raise ValueError("faltan los contadores de red Ruby")

        latency = values[f"{LATENCY}::mean"]
        samples = int(values[f"{LATENCY}::samples"])
        invalidations = []
        for group in TRANSITIONS[protocol]:
            count = 0
            for transition in group:
                name = L1 + transition
                count += int(values.get(name + "::total", values.get(name, "0")))
            invalidations.append(count)

        gemm = case == "gemm_n128"
        return (
            protocol, "gemm_omp" if gemm else "false_sharing", cores,
            "" if gemm else case, 128 if gemm else "", "" if gemm else 100000,
            ticks, f"{ticks / frequency * 1e6:.6f}", sum(traffic), latency, samples,
            sum(invalidations), *invalidations, os.path.relpath(path, ROOT),
        )
    except (OSError, ValueError, KeyError, ZeroDivisionError) as error:
        raise ValueError(f"{path}: {error}") from error


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("runs_dir", type=Path, help="directorio con las 18 corridas")
    args = parser.parse_args()

    try:
        rows = [
            make_row(args.runs_dir, protocol, cores, case)
            for protocol, cores, case in product(PROTOCOLS, CORES, CASES)
        ]
    except ValueError as error:
        parser.exit(1, f"Error E5: {error}\n")

    writer = csv.writer(sys.stdout)
    writer.writerow(HEADER)
    writer.writerows(rows)


if __name__ == "__main__":
    main()