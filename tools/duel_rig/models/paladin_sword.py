"""Paladin with a sword instead of the lance."""
import os
import runpy

runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "paladin.py"), init_globals={"SWORD": True}, run_name="__main__")
