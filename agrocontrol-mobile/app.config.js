// Configuración dinámica sobre app.json. Producción: compilar con AGRO_SOLO_HTTPS=1 y la APK rechaza http://
// (usesCleartextTraffic = false). En clase el backend corre en la red local con http://, por eso por defecto
// se sigue permitiendo. El servidor de producción ya sirve https con Caddy (compose.prod.yaml).
module.exports = ({ config }) => {
  if (process.env.AGRO_SOLO_HTTPS !== "1") return config;
  let encontrado = false;
  const plugins = config.plugins.map((p) => {
    if (!Array.isArray(p) || p[0] !== "expo-build-properties") return p;
    encontrado = true;
    return [p[0], { ...p[1], android: { ...p[1].android, usesCleartextTraffic: false } }];
  });
  if (!encontrado) throw new Error("app.config.js: falta expo-build-properties en app.json");
  return { ...config, plugins };
};
