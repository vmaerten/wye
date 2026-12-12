# Wye website

The landing page, built with Astro. The Wye components (popup, rules, URL tester) are ported from the design system in `../design/` on the V1 branches and use its tokens.

```sh
pnpm install
pnpm dev        # http://localhost:4321
pnpm build      # static site in dist/
pnpm fmt        # oxfmt
pnpm lint       # oxlint
pnpm run deploy # build, then deploy to wye.vmaerten.fr with the cf CLI
```

A push to `main` that touches `site/` deploys through Workers Builds; other branches get a preview.
