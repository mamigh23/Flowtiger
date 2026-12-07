import java.net.URI
import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseStoreFile = providers.environmentVariable("FLOWTIGER_ANDROID_KEYSTORE_PATH").orNull
val releaseStorePassword = providers.environmentVariable("FLOWTIGER_ANDROID_KEYSTORE_PASSWORD").orNull
val releaseKeyAlias = providers.environmentVariable("FLOWTIGER_ANDROID_KEY_ALIAS").orNull
val releaseKeyPassword = providers.environmentVariable("FLOWTIGER_ANDROID_KEY_PASSWORD").orNull
val releaseBuildRequested = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true)
}

if (releaseBuildRequested) {
    val missingSigning = listOf(
        "FLOWTIGER_ANDROID_KEYSTORE_PATH" to releaseStoreFile,
        "FLOWTIGER_ANDROID_KEYSTORE_PASSWORD" to releaseStorePassword,
        "FLOWTIGER_ANDROID_KEY_ALIAS" to releaseKeyAlias,
        "FLOWTIGER_ANDROID_KEY_PASSWORD" to releaseKeyPassword,
    ).filter { it.second.isNullOrBlank() }.map { it.first }

    if (missingSigning.isNotEmpty()) {
        throw GradleException(
            "Android release durduruldu: imza değişkenleri eksik (${missingSigning.joinToString()}). Debug imzası release için kullanılamaz.",
        )
    }

    val encodedDefines = gradle.startParameter.projectProperties["dart-defines"].orEmpty()
    val dartDefines = encodedDefines.split(',').mapNotNull { encoded ->
        val decoded = runCatching {
            String(Base64.getDecoder().decode(encoded), Charsets.UTF_8)
        }.getOrNull() ?: return@mapNotNull null
        val separator = decoded.indexOf('=')
        if (separator <= 0) null else decoded.substring(0, separator) to decoded.substring(separator + 1)
    }.toMap()
    val apiBaseUrl = dartDefines["API_BASE_URL"]
    val appEnvironment = dartDefines["APP_ENV"]
    val apiUri = apiBaseUrl?.let { runCatching { URI(it) }.getOrNull() }
    val apiHost = apiUri?.host?.lowercase()?.trim('[', ']')
    val localOrTestHost = apiHost.isNullOrBlank() ||
        apiHost == "localhost" || apiHost.endsWith(".localhost") ||
        apiHost == "0.0.0.0" || apiHost.startsWith("127.") ||
        apiHost == "::1" || apiHost == "::" ||
        apiHost == "example.com" || apiHost.endsWith(".example.com") ||
        apiHost == "example.org" || apiHost.endsWith(".example.org") ||
        apiHost == "example.net" || apiHost.endsWith(".example.net") ||
        apiHost.endsWith(".example") ||
        apiHost.endsWith(".test") || apiHost.endsWith(".invalid") ||
        apiHost.endsWith(".local")
    val apiPath = apiUri?.path?.trimEnd('/')
    if (appEnvironment != "production" || apiUri?.scheme != "https" ||
        localOrTestHost || apiUri.userInfo != null || apiUri.query != null ||
        apiUri.fragment != null || apiPath?.endsWith("/api/v1") != true) {
        throw GradleException(
            "Android release durduruldu: APP_ENV=production ve HTTPS API_BASE_URL (.../api/v1) zorunludur; localhost/test adresi kullanılamaz.",
        )
    }
}

android {
    namespace = "com.flowtiger.flowtiger"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.flowtiger.flowtiger"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            releaseStoreFile?.let { storeFile = file(it) }
            releaseStorePassword?.let { storePassword = it }
            releaseKeyAlias?.let { keyAlias = it }
            releaseKeyPassword?.let { keyPassword = it }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
