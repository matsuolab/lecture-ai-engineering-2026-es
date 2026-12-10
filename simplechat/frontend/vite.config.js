import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  build: {
    // Terraform sube frontend/build mediante terraform/frontend_upload.tf.
    outDir: 'build',
    // Los componentes de Amplify hacen que el paquete JS ronde los 800 kB. Omitir la advertencia de tamaño.
    chunkSizeWarningLimit: 1000,
  },
});
