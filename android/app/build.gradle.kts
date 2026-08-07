import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Datos del almacén de claves con el que se firma la app publicada. El fichero
// queda fuera del repositorio (lo ignora `.gitignore`) porque lleva las
// contraseñas; `android/key.properties.example` explica cómo crearlo.
//
// Si no está, la compilación no falla: se sigue firmando con la clave de
// depuración, que es lo que necesita quien solo quiere ejecutar el proyecto.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use(::load)
}

android {
    namespace = "com.celes.nutricion"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.celes.nutricion"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Solo se declara si hay `key.properties`. Un `signingConfig` con rutas
        // vacías no da un aviso: rompe la compilación.
        if (keystoreProperties.isNotEmpty()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                // La ruta se resuelve desde `android/`, así que un keystore
                // guardado ahí al lado se referencia por su nombre a secas.
                storeFile = keystoreProperties.getProperty("storeFile")
                    ?.let { rootProject.file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Sin `key.properties` se firma con la clave de depuración, que es
            // la que trae Flutter de serie. Sirve para probar, pero esa clave se
            // regenera al cambiar de máquina, y entonces Android rechaza
            // instalar la versión nueva encima de la vieja: hay que desinstalar,
            // y desinstalar se lleva por delante la base de datos del usuario.
            // Por eso la app que se reparte tiene que ir con la clave propia.
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
