#!/usr/bin/env python3
"""Export the existing CNN checkpoint for the TDLAS C++ inference runtime."""

import argparse
from pathlib import Path
import sys

import torch


CONTRACT = "1 10000 133 2 1e-8 ratio"


def export_model(source_dir, checkpoint_path, output_path):
    sys.path.insert(0, str(Path(source_dir).resolve()))
    from model import CNNAttentionModel

    torch.set_num_threads(4)
    model = CNNAttentionModel().cpu().eval()
    checkpoint = torch.load(checkpoint_path, map_location="cpu", weights_only=True)
    model.load_state_dict(checkpoint["model_state_dict"], strict=True)
    scripted = torch.jit.script(model)
    with torch.inference_mode():
        sample = torch.linspace(0, 1, 20000).reshape(2, 1, 10000)
        torch.testing.assert_close(scripted(sample), model(sample), rtol=1e-6, atol=1e-7)
    output_path = Path(output_path)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    torch.jit.save(scripted, str(output_path), _extra_files={"tdlas_ai_contract": CONTRACT})
    print(f"Exported {output_path}")
    return model


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", required=True, help="CNN src directory containing model.py")
    parser.add_argument("--checkpoint", required=True)
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    export_model(args.source_dir, args.checkpoint, args.output)
