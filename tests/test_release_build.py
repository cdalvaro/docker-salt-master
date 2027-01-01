"""Run with python3 tests/test_release_build.py (stdlib only)."""

import contextlib
import hashlib
import io
import json
import os
import pathlib
import re
import runpy
import subprocess
import sys
import tarfile
import tempfile
import unittest
from unittest.mock import patch

ROOT = pathlib.Path(__file__).resolve().parents[1]


class ReleaseBuildTests(unittest.TestCase):
    def test_release_lock_files(self):
        archive = io.BytesIO()
        with tarfile.open(fileobj=archive, mode="w:gz") as tar:
            for version in ("3.9", "3.10"):
                member = tarfile.TarInfo(f"salt-3008.3.post1/requirements/static/pkg/py{version}/linux.lock")
                content = b"certifi==2026.10.19\n"
                member.size = len(content)
                tar.addfile(member, io.BytesIO(content))
        data = archive.getvalue()
        url = "https://github.com/saltstack/salt/releases/download/v3008.3-1/salt-3008.3-1.tar.gz"
        for valid in (True, False):
            with self.subTest(valid_checksum=valid), tempfile.TemporaryDirectory() as tmp:
                checksum = hashlib.sha512(data).hexdigest() if valid else "0" * 128
                responses = {url: data, url + ".SHA512": checksum.encode()}
                output = io.StringIO()
                with patch.object(sys, "argv", ["salt-ssh-locks.py", "3008.3-1", tmp]), \
                        patch("urllib.request.urlopen", side_effect=lambda request: io.BytesIO(responses[request])), \
                        contextlib.redirect_stdout(output):
                    if valid:
                        runpy.run_path(str(ROOT / "assets/build/salt-ssh-locks.py"))
                        self.assertEqual(output.getvalue(), "3.9\n3.10\n")
                        self.assertEqual((pathlib.Path(tmp) / "3.10.lock").read_bytes(), content)
                    else:
                        with self.assertRaisesRegex(SystemExit, "SHA512"):
                            runpy.run_path(str(ROOT / "assets/build/salt-ssh-locks.py"))
                        self.assertEqual(list(pathlib.Path(tmp).iterdir()), [])

    def test_basic_salt_versions(self):
        # Run the real parsing/comparison block, mocking only the Salt CLI output.
        basic = (ROOT / "tests/basic/test.sh").read_text()
        block = basic.split("# Check salt versions\n", 1)[1].split(
            'echo "==> Checking salt-minion service ..."', 1
        )[0]
        script = f'''
        IMAGE_NAME=unused PLATFORM=linux/amd64 SCRIPT_PATH="{ROOT}/tests/basic"
        source "{ROOT}/tests/lib/common.sh"
        container_log() {{ :; }}
        master_log() {{ :; }}
        builtin_minion_log() {{ :; }}
        minion_log() {{ :; }}
        SALT_VERSION="$1"; MASTER_VERSION="$2"; MINION_VERSION="$3"
        docker-exec() {{
          if [[ "$1" == salt-master ]]; then
            printf 'Salt Version:\\n          Salt: %s\\n' "$MASTER_VERSION"
          else
            printf 'Salt Version:\\n          Salt: %s\\n' "$MINION_VERSION"
          fi
        }}
        ''' + block
        cases = [
            ("3008.3", "3008.3", 0),
            ("3008.3-1", "3008.3-1", 0),
            ("3008.3-1", "3008.3", 1),
            ("3008.3", "3008.3-1", 1),
            ("3008.3-1", "3008.3-2", 1),
            ("3008.0rc4", "3008.0rc4", 0),
            ("3008.0rc4", "3008.0rc4-0-gabcdef0", 0),
            ("3008.0rc4", "3008.0rc4+0.gabcdef0", 0),
            ("3008.0rc4", "3008.0rc3-0-gabcdef0", 1),
            ("3008.0rc4", "3008.0rc4-1-gabcdef0", 1),
            ("3008.0rc4", "3008.0rc4+1.gabcdef0", 1),
            ("3008.0rc4", "3008.0rc4-1", 1),
            ("3008.0rc4", "3008.0rc4-0-gabcdef0-dirty", 1),
            ("3008.0rc4-1", "3008.0rc4-1", 0),
            ("3008.0rc4", "3008.0", 1),
            ("3008.0", "3008.0rc4", 1),
            ("3008.3-1", "", 1),
        ]
        for expected, actual, status in cases:
            for target in ("master", "minion"):
                with self.subTest(expected=expected, actual=actual, target=target):
                    master, minion = (actual, expected) if target == "master" else (expected, actual)
                    result = subprocess.run(
                        ["bash", "-e", "-c", script, "version-regression", expected, master, minion],
                        capture_output=True, text=True, check=False,
                    )
                    self.assertEqual(result.returncode, status, result.stdout + result.stderr)
                    if status == 0:
                        self.assertIn(f"Expected: {expected}\n", result.stdout)

    def test_image_revision_guards(self):
        # Mock only git's read output; execute the real shell guard functions.
        git = '''
        git() {
          if [[ "$1" == diff ]]; then
            if [[ "$*" == *VERSION_LTS* ]]; then
              [[ "$BUMP" == yes ]] && printf 'VERSION_LTS\\n'
            elif [[ "$IMAGE_CHANGED" == yes ]]; then
              printf 'assets/build/salt-ssh-locks.py\\n'
            fi
            return 0
          fi
          if [[ "$2" == base:Dockerfile ]]; then
            printf 'ENV IMAGE_REVISION="%s"\\n' "$OLD_REVISION"
          else
            printf 'ENV IMAGE_REVISION="%s"\\n' "$NEW_REVISION"
          fi
        }
        '''
        cases = [
            ("yes", "yes", "", "", 0),
            ("yes", "yes", "", "_1", 1),
            ("no", "yes", "", "", 1),
            ("no", "yes", "", "_1", 0),
            ("no", "no", "", "", 0),
        ]
        for bump, changed, old, new, expected in cases:
            with self.subTest(bump=bump, image_changed=changed, revision=new), tempfile.TemporaryDirectory() as tmp:
                pathlib.Path(tmp, "Dockerfile").write_text(f'ENV IMAGE_REVISION="{new}"\n')
                script = f'source "{ROOT}/.github/workflows/ci_tools.sh"\n' + git
                script += f'BUMP={bump}; IMAGE_CHANGED={changed}; OLD_REVISION="{old}"; NEW_REVISION="{new}"\n'
                script += 'check_image_revision_reset base head\ncheck_image_revision_changed base head\n'
                result = subprocess.run(["bash", "-e", "-c", script], cwd=tmp, capture_output=True, text=True, check=False)
                self.assertEqual(result.returncode, expected, result.stdout + result.stderr)

    def test_publish_paths(self):
        # The paths that publish a new image are the ones a release compares before promoting an image.
        workflow = (ROOT / ".github/workflows/publish.yml").read_text()
        block = re.search(r"^    paths:\n((?:      - .+\n)+)", workflow, re.MULTILINE).group(1)
        paths = [re.sub(r"/\*\*$", "", line.split("- ", 1)[1].strip()) for line in block.splitlines()]
        result = subprocess.run(
            ["bash", "-e", "-c", f'source "{ROOT}/.github/workflows/ci_tools.sh"; printf "%s\\n" "${{IMAGE_PATHS[@]}}"'],
            capture_output=True, text=True, check=True,
        )
        self.assertEqual(paths, result.stdout.split())
        for path in paths:
            self.assertTrue((ROOT / path).exists(), path)

    def test_image_promotion(self):
        # Mock the registries and git's read output; execute the real shell functions.
        mocks = r"""
        docker() {
          local image="$4" format="$6"
          [[ "$1 $2 $3 $5" == "buildx imagetools inspect --format" ]] || return 2
          if [[ "$format" == *Manifest* ]]; then
            local digest=base; [[ "$image" == *-gui ]] && digest=gui
            [[ "$image" == "$UNREADABLE"* ]] && return 1
            [[ "$image" == "$OTHER"* ]] && digest=other
            echo "{\"digest\":\"sha256:$digest\"}"
          else
            case "$image" in
              cdalvaro/docker-salt-master@sha256:base) printf '%s\n' "$BASE_IMAGE" ;;
              cdalvaro/docker-salt-master@sha256:gui) printf '%s\n' "$GUI_IMAGE" ;;
              *) return 2 ;;
            esac
          fi
        }
        git() {
          case "$1" in
            rev-parse) [[ "$4" == "$KNOWN_COMMIT^{commit}" ]] ;;
            diff) printf '%s\n' "$*" >>"$GIT_LOG"; [[ "$CHANGED" == no ]] ;;
          esac
        }
        """
        platforms = ("linux/amd64", "linux/arm64")

        def image(version="3008.7_19", revision="efc96160", platforms=platforms, layers=None, **other):
            labels = {"org.opencontainers.image.version": version, "org.opencontainers.image.revision": revision}
            layers = layers or {platform: [f"sha256:{platform}-os", f"sha256:{platform}-base"] for platform in platforms}
            configs = {
                platform: {
                    "config": {"Labels": dict(labels, **other.get(platform, {}))},
                    "rootfs": {"type": "layers", "diff_ids": layers[platform]},
                } for platform in platforms
            }
            return json.dumps(configs if len(platforms) > 1 else configs[platforms[0]])

        def gui(base_layers=None, platforms=platforms, **other):
            base_layers = base_layers or {
                platform: [f"sha256:{platform}-os", f"sha256:{platform}-base"] for platform in platforms
            }
            layers = {platform: base_layers[platform] + [f"sha256:{platform}-gui"] for platform in platforms}
            return image(platforms=platforms, layers=layers, **other)

        old_arm64 = {
            "linux/amd64": ["sha256:linux/amd64-os", "sha256:linux/amd64-base"],
            "linux/arm64": ["sha256:linux/arm64-os", "sha256:linux/arm64-old"],
        }
        ok = {"base": image(), "gui": gui(), "known": "efc96160", "changed": "no", "other": "-", "unreadable": "-"}
        both, only_base, none = ("sha256:base", "sha256:gui"), ("sha256:base", ""), ("", "")
        cases = [
            ("promoted", {}, both),
            ("single platform", {"base": image(platforms=platforms[:1]), "gui": gui(platforms=platforms[:1])}, both),
            ("another version", {"base": image(version="3008.7_18")}, none),
            ("another salt version", {"base": image(version="3009.1_19")}, none),
            ("without labels", {"base": json.dumps({"linux/amd64": {"config": {}}})}, none),
            ("platforms of different builds",
             {"base": image(**{"linux/arm64": {"org.opencontainers.image.revision": "c93c39ab"}}), "known": "c93c39ab"},
             none),
            ("unknown commit", {"known": "c93c39ab"}, none),
            ("revision is not a commit", {"base": image(revision="--output=x"), "known": "--output=x"}, none),
            ("image files changed", {"changed": "yes"}, none),
            ("a registry has another image", {"other": "quay.io/"}, none),
            ("a registry can not be read", {"unreadable": "public.ecr.aws/"}, none),
            ("gui of another version", {"gui": gui(version="3008.7_18")}, only_base),
            ("gui in a registry is another image", {"other": "quay.io/cdalvaro/docker-salt-master:latest-gui"}, only_base),
            # A retry of the build of main that publishes latest and fails before latest-gui:
            # same version and revision, but the SaltGUI image still has the layers of the previous base image.
            ("gui built on another base", {"gui": gui(base_layers=old_arm64)}, only_base),
            ("gui without a platform of the base", {"gui": gui(platforms=platforms[:1])}, only_base),
            ("gui is the base image", {"gui": image(layers={p: [] for p in platforms})}, only_base),
            ("base without layers", {"base": image(layers={p: [] for p in platforms})}, only_base),
        ]
        for name, changes, (base, gui_digest) in cases:
            case = dict(ok, **changes)
            with self.subTest(name), tempfile.TemporaryDirectory() as tmp:
                output, git_log = pathlib.Path(tmp, "output"), pathlib.Path(tmp, "git")
                script = f'source "{ROOT}/.github/workflows/ci_tools.sh"\n' + mocks
                script += "export_images_to_promote 3008.7_19 abcdef12\n"
                env = {
                    "PATH": os.environ["PATH"], "GITHUB_OUTPUT": str(output), "GIT_LOG": str(git_log),
                    "IMAGE_NAME": "cdalvaro/docker-salt-master", "EXTRA_REGISTRIES": "ghcr.io quay.io public.ecr.aws",
                    "BASE_IMAGE": case["base"], "GUI_IMAGE": case["gui"], "KNOWN_COMMIT": case["known"],
                    "CHANGED": case["changed"], "OTHER": case["other"], "UNREADABLE": case["unreadable"],
                }
                result = subprocess.run(["bash", "-e", "-c", script], env=env, capture_output=True, text=True, check=False)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertEqual(output.read_text(), f"base={base}\ngui={gui_digest}\n", result.stdout + result.stderr)
                if base:
                    self.assertIn("cdalvaro/docker-salt-master:latest (sha256:base)", result.stderr)
                    self.assertIn("efc96160 abcdef12 -- Dockerfile Dockerfile.gui", git_log.read_text())
                if gui_digest:
                    self.assertIn("cdalvaro/docker-salt-master:latest-gui (sha256:gui)", result.stderr)

    def test_wait_for_main_build(self):
        # Mock the GitHub API with the number of unfinished builds of each check; "error" is a failed request.
        script = f'source "{ROOT}/.github/workflows/ci_tools.sh"\n' + r"""
        gh() {
          printf '%s\n' "$*" >>"$GH_LOG"
          local answer; answer=$(sed -n "$(grep -c '^api' "$GH_LOG")p" <<<"${ANSWERS// /$'\n'}")
          [[ "$answer" != error ]] && printf '%s\n' "${answer:-1}"
        }
        sleep() { printf 'sleep %s\n' "$1" >>"$GH_LOG"; }
        wait_for_main_build abcdef12 "$TIMEOUT" 30
        """
        cases = [
            ("no build", "0", 60, 1, 0, "No build of abcdef12 in main is running."),
            ("build in progress", "1 1 0", 60, 3, 2, "No build of abcdef12 in main is running."),
            ("build too long", "1 1 1 1", 60, 3, 2, "has not finished after 60 seconds."),
            ("request failed", "1 error", 60, 2, 1, "can not be read."),
        ]
        for name, answers, timeout, requests, sleeps, message in cases:
            with self.subTest(name), tempfile.TemporaryDirectory() as tmp:
                log = pathlib.Path(tmp, "gh")
                env = {
                    "PATH": os.environ["PATH"], "GH_LOG": str(log), "ANSWERS": answers, "TIMEOUT": str(timeout),
                    "GITHUB_REPOSITORY": "cdalvaro/docker-salt-master",
                }
                # The time limit turns a wait that never ends into a failure
                result = subprocess.run(
                    ["bash", "-e", "-c", script], env=env, capture_output=True, text=True, check=False, timeout=30,
                )
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertIn(message, result.stdout.splitlines()[-1])
                calls = log.read_text().splitlines()
                self.assertEqual([len([c for c in calls if c.startswith(p)]) for p in ("api", "sleep 30")], [requests, sleeps])
                self.assertIn("repos/cdalvaro/docker-salt-master/actions/workflows/publish.yml/runs", calls[0])
                self.assertIn("head_sha=abcdef12 -f event=push", calls[0])

    def test_promote_image(self):
        script = f'source "{ROOT}/.github/workflows/ci_tools.sh"\n'
        script += 'docker() { printf "%s\\n" "$*" >>"$DOCKER_LOG"; [[ "$*" != *"$FAIL"* ]]; }\n'
        script += 'promote_image sha256:main "$TAGS"\n'
        tags = [
            "cdalvaro/docker-salt-master:3008.7_19-gui", "ghcr.io/cdalvaro/docker-salt-master:3008.7_19-gui",
            "cdalvaro/docker-salt-master:lts-gui", "ghcr.io/cdalvaro/docker-salt-master:lts-gui",
        ]
        for fail, status, calls in (("nothing", 0, 4), ("ghcr.io", 1, 2)):
            with self.subTest(fail=fail), tempfile.TemporaryDirectory() as tmp:
                log = pathlib.Path(tmp, "docker")
                env = {"PATH": os.environ["PATH"], "DOCKER_LOG": str(log), "TAGS": ",".join(tags), "FAIL": fail}
                result = subprocess.run(["bash", "-e", "-c", script], env=env, capture_output=True, text=True, check=False)
                self.assertEqual(result.returncode, status, result.stdout + result.stderr)
                expected = [
                    f"buildx imagetools create --tag {tag} {tag.rsplit(':', 1)[0]}@sha256:main" for tag in tags[:calls]
                ]
                self.assertEqual(log.read_text().splitlines(), expected)

    def test_publish_image(self):
        script = f'source "{ROOT}/.github/workflows/ci_tools.sh"\n'
        script += 'docker() { printf "%s\\n" "$*" >>"$DOCKER_LOG"; }\n'
        script += 'publish_image "$TAGS" gui "$DIGESTS"\n'
        tags = ["cdalvaro/docker-salt-master:latest-gui", "ghcr.io/cdalvaro/docker-salt-master:latest-gui"]
        amd64, arm64, base = ("sha256:" + letter * 64 for letter in "abc")
        cases = (
            ("all the platforms", {"amd64": amd64, "arm64": arm64}, 0),
            ("a platform is missing", {"amd64": amd64}, 1),
            ("an empty digest", {"amd64": amd64, "arm64": ""}, 1),
            ("not a digest", {"amd64": amd64, "arm64": "latest"}, 1),
        )
        for name, digests, status in cases:
            with self.subTest(name), tempfile.TemporaryDirectory() as tmp:
                for arch, digest in digests.items():
                    directory = pathlib.Path(tmp, f"digests-{arch}")
                    directory.mkdir()
                    (directory / "gui").write_text(f"{digest}\n")
                    (directory / "base").write_text(f"{base}\n")
                log = pathlib.Path(tmp, "docker")
                env = {
                    "PATH": os.environ["PATH"], "DOCKER_LOG": str(log), "TAGS": ",".join(tags), "DIGESTS": tmp,
                    "IMAGE_NAME": "cdalvaro/docker-salt-master", "ARCHITECTURES": "amd64 arm64",
                    "GITHUB_REPOSITORY": "cdalvaro/docker-salt-master",
                }
                result = subprocess.run(["bash", "-e", "-c", script], env=env, capture_output=True, text=True, check=False)
                self.assertEqual(result.returncode, status, result.stdout + result.stderr)
                if status:
                    # Nothing is published without the images of all the platforms
                    self.assertFalse(log.exists())
                    continue
                expected = (
                    "buildx imagetools create --annotation"
                    " index:org.opencontainers.image.description=https://github.com/cdalvaro/docker-salt-master"
                    f" --tag {tags[0]} --tag {tags[1]}"
                    f" cdalvaro/docker-salt-master@{amd64} cdalvaro/docker-salt-master@{arm64}"
                )
                self.assertEqual(log.read_text().splitlines(), [expected])

    def test_publish_architectures(self):
        # The publish job joins the images of the architectures that the build job builds,
        # and a pull request reads the cache that the build job exports for its architecture.
        publish = (ROOT / ".github/workflows/publish.yml").read_text()
        pull_request = (ROOT / ".github/workflows/build-and-test.yml").read_text()
        architectures = re.search(r"^  ARCHITECTURES: (.+)$", publish, re.MULTILINE).group(1).split()
        self.assertEqual(re.findall(r"^            arch: (\S+)$", publish, re.MULTILINE), architectures)
        self.assertEqual(re.findall(r"^            arch: (\S+)$", pull_request, re.MULTILINE), architectures)
        self.assertIn("format('type=gha,mode=max,scope=base-{0}', matrix.arch)", publish)
        self.assertIn("cache-from: type=gha,scope=base-${{ matrix.arch }}\n", pull_request)


if __name__ == "__main__":
    unittest.main()
