import unittest
from unittest.mock import MagicMock, patch
import sys
from opendrop.cli import canonicalize_email, canonicalize_phone, AirDropCli


class TestCanonicalization(unittest.TestCase):
    def test_email_lowercase(self):
        self.assertEqual(canonicalize_email("User@Example.com"), "user@example.com")

    def test_email_remove_plus_suffix(self):
        self.assertEqual(canonicalize_email("user+tag@example.com"), "user@example.com")
        self.assertEqual(canonicalize_email("User+Tag@Example.COM"), "user@example.com")

    def test_email_no_tag(self):
        self.assertEqual(canonicalize_email("user@example.com"), "user@example.com")

    def test_email_multiple_plus(self):
        self.assertEqual(
            canonicalize_email("user+tag+more@example.com"), "user@example.com"
        )

    def test_phone_remove_non_digits(self):
        self.assertEqual(canonicalize_phone("+1234567890"), "1234567890")
        self.assertEqual(canonicalize_phone("(123) 456-7890"), "1234567890")
        self.assertEqual(canonicalize_phone("123-456-7890"), "1234567890")
        self.assertEqual(canonicalize_phone("123 456 7890"), "1234567890")


class TestAirDropCliIntegration(unittest.TestCase):
    @patch("opendrop.cli.AirDropCli.receive")
    @patch("opendrop.cli.AirDropCli.find")
    @patch("opendrop.cli.AirDropCli.send")
    @patch("opendrop.cli.AirDropBrowser")
    @patch("opendrop.cli.AirDropServer")
    def test_canonicalization_integration(
        self, mock_server, mock_browser, mock_send, mock_find, mock_receive
    ):
        # Test receive action with email and phone
        # Note: AirDropConfig does some cert generation/loading, which might require file access.
        # However, AirDropConfig checks for existence of files.
        # We might need to mock AirDropConfig too or let it run (it uses temp/home dirs).
        # To avoid side effects, we should mock AirDropConfig?
        # But we want to check cli.config values.
        # Let's see if AirDropCli instantiation causes issues.

        args = ["receive", "-e", "User+Tag@Example.com", "-p", "+1 (555) 123-4567"]
        cli = AirDropCli(args)

        self.assertEqual(cli.config.email, ["user@example.com"])
        self.assertEqual(cli.config.phone, ["15551234567"])

    @patch("opendrop.cli.AirDropCli.receive")
    @patch("opendrop.cli.AirDropBrowser")
    @patch("opendrop.cli.AirDropServer")
    def test_none_args(self, mock_server, mock_browser, mock_receive):
        args = ["receive"]
        cli = AirDropCli(args)
        self.assertEqual(cli.config.email, [])
        self.assertEqual(cli.config.phone, [])
