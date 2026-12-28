import { resolve } from 'node:path';
import { defineConfig } from 'vite';

export default defineConfig({
  root: '.',
  publicDir: 'public',
  build: {
    outDir: resolve(__dirname, '../web'),
    // Keep web/admin/ and existing icon assets intact while updating PWA & /download output.
    emptyOutDir: false,
    rollupOptions: {
      input: {
        pwa: resolve(__dirname, 'index.html'),
        download: resolve(__dirname, 'download/index.html'),
      },
    },
  },
});
