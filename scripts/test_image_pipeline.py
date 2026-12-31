#!/usr/bin/env python3
"""Regression checks for the guest image binary and nightly build wiring."""

from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]


class ImagePipelineTest(unittest.TestCase):
    def test_containerfiles_use_the_sandbox_binary(self):
        for name in ("Containerfile.minimal", "Containerfile.nemoclaw"):
            with self.subTest(containerfile=name):
                text = (ROOT / "images" / "hermes" / name).read_text()
                self.assertIn(
                    "ARG OPENSHELL_SANDBOX_IMAGE=localhost/openshell-sandbox:kubevirt",
                    text,
                )
                self.assertIn(
                    "FROM ${OPENSHELL_SANDBOX_IMAGE} AS openshell-sandbox", text
                )
                self.assertIn(
                    "COPY --from=openshell-sandbox /openshell-sandbox "
                    "/opt/openshell/bin/openshell-sandbox",
                    text,
                )
                self.assertNotIn(
                    "COPY --from=openshell-supervisor /openshell-supervisor", text
                )

    def test_nightly_builds_and_consumes_the_sandbox_image(self):
        workflow = (ROOT / ".github" / "workflows" / "nightly-rebuild.yml").read_text()
        self.assertIn("build-openshell-sandbox:", workflow)
        self.assertIn("stage-prebuilt-binaries.sh sandbox", workflow)
        self.assertIn("docker-build-image.sh sandbox", workflow)
        self.assertIn(
            '--build-arg "OPENSHELL_SANDBOX_IMAGE=${REGISTRY}/openshell-sandbox:nightly"',
            workflow,
        )
        self.assertNotIn('--build-arg "OPENSHELL_SUPERVISOR_IMAGE=', workflow)
        self.assertIn("git fetch upstream v0", workflow)
        self.assertIn("git rebase upstream/v0", workflow)
        self.assertIn("repository: NVIDIA/OpenShell", workflow)
        self.assertIn("ref: d95bab54367b9af50c400504a83a68192e4b01e6", workflow)


if __name__ == "__main__":
    unittest.main()
