# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183

#############
# Create base image.

FROM node:26.15.1-alpine@sha256:5f34ae846dc28d3666d2929d94301a3cf79ca946c36f467525ee869dfb171e33 AS base-image

# The `CI` environment variable must be set for pnpm to run in headless mode
ENV CI=true

WORKDIR /srv/app/

RUN npm i -g pnpm


#############
# Serve Strapi in development mode.

FROM base-image AS development

ENV CI=false

RUN mkdir \
        /srv/.pnpm-store \
        /srv/app/node_modules \
    && chown node:node \
        /srv/.pnpm-store \
        /srv/app/node_modules

VOLUME /srv/.pnpm-store
VOLUME /srv/app
VOLUME /srv/app/node_modules

# hadolint ignore=DL3066
USER node

ENTRYPOINT ["/srv/app/docker-entrypoint.sh"]
CMD ["pnpm", "run", "develop"]
EXPOSE 1337


################################################################################
# Prepare

FROM base-image AS prepare

COPY ./pnpm-lock.yaml ./package.json ./pnpm-workspace.yaml ./
COPY ./patches/ ./patches/

RUN --mount=type=cache,id=pnpm-store,target=/root/.local/share/pnpm/store \
    pnpm fetch

COPY ./ ./

RUN pnpm install --offline

################################################################################
# Lint

FROM prepare AS lint

RUN pnpm run lint


################################################################################
# Build

FROM prepare AS build

ENV NODE_ENV=production

RUN pnpm run build \
  && pnpm install --ignore-scripts --prod


################################################################################
FROM build AS production

# Remove the package managers and pnpm's store, which the server never runs and whose packages would only add vulnerabilities to the image.
# renovate: datasource=repology depName=alpine_3_25/vips-dev
ARG VIPS_DEV_VERSION="8.19.0-r0"
RUN --mount=type=cache,id=apk-cache,target=/var/cache/apk \
    apk add --no-cache vips-dev="${VIPS_DEV_VERSION}" \
    && npm rm -g pnpm \
    && rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx /root/.local/share/pnpm

ARG NODE_ENV=production
ENV NODE_ENV=${NODE_ENV}
ENV PATH=/srv/app/node_modules/.bin:$PATH

COPY --from=lint /srv/app/package.json /dev/null

# hadolint ignore=DL3066
USER node

ENTRYPOINT ["/srv/app/docker-entrypoint.sh"]
CMD ["strapi", "start"]
EXPOSE 1337
