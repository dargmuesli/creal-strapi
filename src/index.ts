import type { Core } from '@strapi/strapi'

export default {
  async bootstrap({ strapi }: { strapi: Core.Strapi }) {
    // Nothing here needs visitor accounts, but Strapi allows public sign-up by default and keeps that setting in the database, so every start turns it off.
    const store = strapi.store({
      type: 'plugin',
      name: 'users-permissions',
      key: 'advanced',
    })
    const settings = (await store.get({})) as Record<string, unknown>

    await store.set({ value: { ...settings, allow_register: false } })
  },
}
