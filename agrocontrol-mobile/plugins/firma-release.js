// Plugin de configuración de Expo: firma la APK/AAB release con la clave PROPIA de AgroControl.
// android/ se genera en cada compilación (expo prebuild), así que la firma no se escribe a mano: este plugin
// modifica android/app/build.gradle al generarlo.
//
// La clave NUNCA está en el repositorio. Se toma de variables de entorno (en GitHub, de los secretos):
//   AGRO_KEYSTORE           ruta al archivo .jks
//   AGRO_KEYSTORE_PASSWORD  contraseña del almacén
//   AGRO_KEY_ALIAS          alias de la clave
//   AGRO_KEY_PASSWORD       contraseña de la clave
// Sin AGRO_KEYSTORE se firma con la clave de depuración, como antes (sirve para probar, no para publicar).
const { withAppBuildGradle } = require("expo/config-plugins");

const MARCA = "// agrocontrol: firma release";

const BLOQUE_FIRMA = `
        release {
            ${MARCA}
            if (System.getenv("AGRO_KEYSTORE")) {
                storeFile file(System.getenv("AGRO_KEYSTORE"))
                storePassword System.getenv("AGRO_KEYSTORE_PASSWORD")
                keyAlias System.getenv("AGRO_KEY_ALIAS")
                keyPassword System.getenv("AGRO_KEY_PASSWORD")
            }
        }`;

const USO_RELEASE = 'signingConfig System.getenv("AGRO_KEYSTORE") ? signingConfigs.release : signingConfigs.debug';

// Transformación pura (se prueba en tests/firmaRelease.test.ts). Falla en voz alta si la plantilla de Expo
// cambió y ya no encuentra dónde escribir: mejor un error al compilar que una APK firmada sin querer con debug.
function agregarFirmaRelease(gradle) {
  if (gradle.includes(MARCA)) return gradle; // ya aplicado
  const conBloque = gradle.replace(/signingConfigs\s*\{/, (m) => m + BLOQUE_FIRMA);
  if (conBloque === gradle) throw new Error("firma-release: no se encontró signingConfigs { en build.gradle");

  const inicioRelease = conBloque.search(/buildTypes\s*\{[\s\S]*?release\s*\{/);
  if (inicioRelease < 0) throw new Error("firma-release: no se encontró buildTypes { release { en build.gradle");
  const finRelease = conBloque.slice(inicioRelease).search(/release\s*\{/) + inicioRelease;
  const resto = conBloque.slice(finRelease);
  const cambiado = resto.replace("signingConfig signingConfigs.debug", USO_RELEASE);
  if (cambiado === resto) throw new Error("firma-release: el buildType release no usa signingConfigs.debug");
  return conBloque.slice(0, finRelease) + cambiado;
}

const withFirmaRelease = (config) =>
  withAppBuildGradle(config, (c) => {
    if (c.modResults.language !== "groovy") throw new Error("firma-release: se esperaba build.gradle en Groovy");
    c.modResults.contents = agregarFirmaRelease(c.modResults.contents);
    return c;
  });

module.exports = withFirmaRelease;
module.exports.agregarFirmaRelease = agregarFirmaRelease;
