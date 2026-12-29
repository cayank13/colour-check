# Colour Contrast Checker

A small Flask app, deployed to AWS by a DevSecOps pipeline.

| Folder | What it does |
| --- | --- |
| `app/`, `tests/` | The web app, with unit and component tests |
| `infra/template.yaml` | CloudFormation: server, network, storage, monitoring |
| `ansible/` | Configures the server, releases the app, rolls back if unhealthy |
| `scripts/` | `deploy.sh` and `teardown.sh`, run by the pipeline |
| `.github/workflows/` | `ci.yml` checks pull requests, `cd.yml` deploys `main`, `teardown.yml` deletes everything |

## Run it on your own computer

Needs Python 3.12 or later. In this folder:

    python -m pip install flask==3.1.3 pytest==9.2.0
    python -m pytest
    python -m flask --app app.main:create_app run

Then open http://127.0.0.1:5000.

## Deploy it

Add the repository secrets `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`,
`MY_IP` (ending in `/32`) and `ALERT_EMAIL`, then push to `main`.
