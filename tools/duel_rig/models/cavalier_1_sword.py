"""Cavalier with a sword instead of the lance."""
import os
import runpy

runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavalier_1.py"), init_globals={"SWORD": True}, run_name="__main__")
