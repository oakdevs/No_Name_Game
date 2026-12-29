"""Rider of the teal wyvern (wyvern_teal.py), for every unit that has become a wyvern rider: the same drawing as Vexis, see vexis.py."""
import os
import runpy

runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "vexis.py"), init_globals={"KEY": "wyvern_rider"}, run_name="__main__")
