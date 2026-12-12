# §§deploy_your_startup.project_name§§

A lightweight landing page built with [Astro](https://astro.build), deployed to
[Cloudflare Pages](https://pages.cloudflare.com) via GitHub Actions on push to `main`.

Live: https://§§deploy_your_startup.base_domain§§

## Layout

```
.
├── frontend/                 # Astro site (the only module today)
│   ├── src/
│   ├── public/
│   ├── astro.config.mjs
│   └── package.json
├── make.sh                   # run / build / preview entrypoint
├── mise.toml                 # node version + tasks delegating to make.sh
└── .github/workflows/        # CI/CD
    └── deploy.yml            # build + push to Cloudflare Pages
```

New modules (for example `backend/`) can be added next to `frontend/` without
restructuring the project.

## Development

```bash
./make.sh run    # http://localhost:4321
./make.sh build  # static output in frontend/dist/
```

## Factory checks

[factory.yaml](factory.yaml) selects the verification steps for a feature.
[startup-interface.yaml](startup-interface.yaml) defines the commands and
project documents. The Windmill worker installs Playwright, builds the
Astro site, checks documentation links and runs browser tests against the
local build. The browser check writes a JUnit report. The project's
approval and launch policy comes from the portfolio. Copier preserves both
files when updating your project.

## Deployment

Every push to `main` that touches `frontend/**` triggers
`.github/workflows/deploy.yml`. The workflow requires two secrets:

- `CLOUDFLARE_API_TOKEN` — scoped token with `Cloudflare Pages: Edit` and `Account: Read`
- `CLOUDFLARE_ACCOUNT_ID` — your Cloudflare account ID (`wrangler whoami` shows it)

`startup bootstrap` in pitch mode sets both as repository secrets. Before making
the repository public, run `startup bootstrap` again after the switch: it moves
them into a `production` environment that only `main` can deploy to and requires
approval for workflows from fork pull requests. The deploy job uses that
environment automatically in a public repository.

## Custom Domain

`startup bootstrap` connects §§deploy_your_startup.base_domain§§ and its `www`
subdomain to the Cloudflare Pages project. If that step fails, add the domain
under the project's **Custom domains** settings in Cloudflare; Cloudflare
provisions the certificate automatically.
