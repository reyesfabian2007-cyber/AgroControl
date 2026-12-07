import { createRequire } from "node:module";
import { describe, expect, it } from "vitest";

const require = createRequire(import.meta.url);
const { agregarFirmaRelease } = require("../plugins/firma-release.js") as { agregarFirmaRelease: (g: string) => string };

// Recorte de android/app/build.gradle tal como lo genera la plantilla de Expo 58
const PLANTILLA = `android {
    signingConfigs {
        debug {
            storeFile file('debug.keystore')
            storePassword 'android'
            keyAlias 'androiddebugkey'
            keyPassword 'android'
        }
    }
    buildTypes {
        debug {
            signingConfig signingConfigs.debug
        }
        release {
            // Caution! In production, you need to generate your own keystore file.
            signingConfig signingConfigs.debug
            minifyEnabled enableMinifyInReleaseBuilds
        }
    }
}`;

describe("Firma de la APK release (plugin firma-release)", () => {
  it("agrega la clave release leída de variables de entorno, nunca escrita en el código", () => {
    const g = agregarFirmaRelease(PLANTILLA);
    expect(g).toContain('storeFile file(System.getenv("AGRO_KEYSTORE"))');
    expect(g).not.toMatch(/storePassword '(?!android)/); // ninguna contraseña literal nueva
  });

  it("el release usa la clave propia si existe; el debug sigue con la de depuración", () => {
    const g = agregarFirmaRelease(PLANTILLA);
    const release = g.slice(g.lastIndexOf("release {"));
    expect(release).toContain('System.getenv("AGRO_KEYSTORE") ? signingConfigs.release : signingConfigs.debug');
    const debug = g.slice(g.indexOf("buildTypes"), g.lastIndexOf("release {"));
    expect(debug).toContain("signingConfig signingConfigs.debug");
  });

  it("aplicarlo dos veces no duplica nada", () => {
    const una = agregarFirmaRelease(PLANTILLA);
    expect(agregarFirmaRelease(una)).toBe(una);
  });

  it("si la plantilla cambió, falla en vez de firmar con debug sin avisar", () => {
    expect(() => agregarFirmaRelease("android { }")).toThrow(/firma-release/);
  });
});
