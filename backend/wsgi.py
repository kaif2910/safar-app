"""WSGI entrypoint for Render / Railway / Cloud Run."""

from backend.app import create_app

app = create_app()
