"""Run with python3 tests/test_suites.py (stdlib only)."""

import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
WORKFLOW = ROOT / ".github/workflows/build-and-test.yml"


def matrix_includes():
    """The fields that the include list of the test-suite matrix adds to each suite."""
    source = WORKFLOW.read_text()
    job = re.search(r"^  test-suite:\n(.*?)(?=^  [\w-]+:\n|\Z)", source, re.M | re.S).group(1)
    include = re.search(r"^        include:\n((?:          (?:- |  ).+\n)+)", job, re.M).group(1)
    entries = (dict(re.findall(r"^\s*([\w-]+): (.+)$", entry, re.M)) for entry in re.split(r"^          - ", include, flags=re.M)[1:])
    return {fields.pop("suite"): fields for fields in entries}


def matrix_scripts():
    """The script that each suite of the test-suite matrix runs."""
    source = WORKFLOW.read_text()
    job = re.search(r"^  test-suite:\n(.*?)(?=^  [\w-]+:\n|\Z)", source, re.M | re.S).group(1)
    suites = re.search(r"^        suite:\n((?:          - .+\n)+)", job, re.M).group(1)
    scripts = {name: f"tests/{name}/test.sh" for name in re.findall(r"^          - (.+)$", suites, re.M)}
    for suite, fields in matrix_includes().items():
        if "script" in fields:
            scripts[suite] = fields["script"]
    return scripts


class TestSuitesTests(unittest.TestCase):
    def test_only_saltgui_uses_the_gui_image(self):
        gui_suites = {suite for suite, fields in matrix_includes().items() if fields.get("gui") == "true"}
        self.assertEqual(gui_suites, {"saltgui"})

    def test_every_test_script_runs_in_the_matrix(self):
        scripts = matrix_scripts()
        in_repository = {
            str(path.relative_to(ROOT))
            for path in (ROOT / "tests").glob("*/*.sh")
            if path.parent.name != "lib"
        }
        self.assertEqual(in_repository, set(scripts.values()))

    def test_every_suite_of_the_matrix_has_its_script(self):
        for suite, script in matrix_scripts().items():
            with self.subTest(suite=suite):
                self.assertTrue((ROOT / script).is_file(), script)

    def test_include_only_extends_suites_of_the_matrix(self):
        source = WORKFLOW.read_text()
        suites = set(re.findall(r"^          - ([\w-]+)$", source, re.M))
        for suite in matrix_includes():
            with self.subTest(suite=suite):
                self.assertIn(suite, suites)

    def test_salt_minion_is_installed_for_the_suites_that_start_it(self):
        includes = matrix_includes()
        for suite, script in matrix_scripts().items():
            with self.subTest(suite=suite):
                starts_minion = "setup_and_start_salt_minion" in (ROOT / script).read_text()
                self.assertEqual(includes.get(suite, {}).get("minion") == "true", starts_minion)


if __name__ == "__main__":
    unittest.main()
