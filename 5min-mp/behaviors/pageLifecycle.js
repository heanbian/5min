/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Shared tab-page onShow helpers (tab labels + finish re-alert).
 */

const { updateTabBarLabels } = require('../utils/tabBar');
const { realertFinishIfPending } = require('../utils/alert');

module.exports = Behavior({
  methods: {
    /** @returns {boolean} always true — kept for call-site compatibility */
    preparePage() {
      try {
        updateTabBarLabels();
      } catch (e) {
        /* ignore */
      }
      return true;
    },
  },

  onShow() {
    realertFinishIfPending();
    this.preparePage();
  },
});
