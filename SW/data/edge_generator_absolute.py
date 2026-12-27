"""Lazy loader for the isolated historical absolute-feature C++ extension."""
import os
from pathlib import Path

from torch.utils.cpp_extension import load

_SOURCE = Path(__file__).with_name("edge_generator_absolute.cpp")
_BUILD = Path(os.environ.get(
    "TINYGNN_ABS_BUILD_DIR", "/tmp/tiny_edge_generator_absolute_53279b9"
))
_BUILD.mkdir(parents=True, exist_ok=True)
_EXTENSION = load(
    name="tiny_edge_generator_absolute_53279b9",
    sources=[str(_SOURCE)],
    build_directory=str(_BUILD),
    extra_cflags=["-O2"],
    verbose=False,
)
EdgeGenerator = _EXTENSION.EdgeGenerator
EXTENSION_PATH = Path(_EXTENSION.__file__)
