"""Local publisher checks. Run with /usr/bin/python3 -B scripts/test_publish.py."""
import os
from pathlib import Path
import unittest
from unittest.mock import patch

import publish


class PublisherSDKTests(unittest.TestCase):
    def test_build_ignores_inherited_command_line_tools(self):
        tools = "/Library/Developer/CommandLineTools"
        inherited = dict(DEVELOPER_DIR=tools, SDKROOT=tools + "/SDKs/MacOSX.sdk",
                         TOOLCHAINS="invalid", SWIFT_EXEC=tools + "/usr/bin/swift")
        with patch.dict(os.environ, inherited):
            env = publish.build_environment()
            self.assertEqual(os.environ["SDKROOT"], inherited["SDKROOT"])
        self.assertEqual(env["DEVELOPER_DIR"], str(publish.XCODE))
        self.assertNotIn("SWIFT_EXEC", env)
        self.assertNotIn("TOOLCHAINS", env)
        sdk = Path(env["SDKROOT"]).resolve()
        self.assertIn(publish.XCODE.resolve(), sdk.parents)
        self.assertTrue((sdk / "SDKSettings.plist").is_file())
        swift = publish.run("/usr/bin/xcrun", "--find", "swiftc", env=env)
        self.assertIn(publish.XCODE.resolve(), Path(swift).resolve().parents)

    def test_rejects_missing_or_unrelated_sdk(self):
        for invalid in ("/", str(publish.XCODE / "missing.sdk")):
            with self.subTest(path=invalid), patch.object(publish, "run", return_value=invalid):
                with self.assertRaisesRegex(RuntimeError, "Expected a macOS SDK"):
                    publish.build_environment()


if __name__ == "__main__":
    unittest.main()
