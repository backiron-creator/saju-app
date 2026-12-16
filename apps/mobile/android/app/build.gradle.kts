import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 출시용 서명 키(업로드 키). 둘 중 한 곳에서 읽는다. 둘 다 없으면 개발용(debug) 키로 서명한다.
//  1) 환경 변수: ANDROID_KEYSTORE_PATH, ANDROID_KEYSTORE_PASSWORD (GitHub Actions 가 비밀값으로 넣어 줌)
//     ANDROID_KEY_ALIAS(기본 upload), ANDROID_KEY_PASSWORD(기본은 키 저장소 비밀번호와 같음)
//  2) android/key.properties 파일: storeFile, storePassword, keyAlias, keyPassword (내 컴퓨터에서 만들 때)
// 키 파일과 비밀번호는 절대 저장소에 올리지 않는다(.gitignore). 따라 하는 법: docs/android-release.md
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val releaseStoreFile: String? = System.getenv("ANDROID_KEYSTORE_PATH")?.takeIf { it.isNotBlank() }
    ?: keyProps.getProperty("storeFile")
val releaseStorePassword: String? = System.getenv("ANDROID_KEYSTORE_PASSWORD")?.takeIf { it.isNotBlank() }
    ?: keyProps.getProperty("storePassword")
val hasReleaseKey = releaseStoreFile != null && releaseStorePassword != null && file(releaseStoreFile).exists()

// 시험용 APK(Releases 에서 받아 까는 것)만 앱 안 업데이트용 설치 권한을 넣는다(src/sideload).
// 플레이스토어용 AAB 를 만들 때는 SAJU_SIDELOAD 를 넣지 않는다(구글 정책).
val sideload = System.getenv("SAJU_SIDELOAD") == "true"

android {
    namespace = "app.saju.saju_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // 앱 고유 ID. 플레이스토어에 한 번 올리면 바꿀 수 없다(Firebase·결제 설정도 이 값에 묶여 있음).
        applicationId = "app.saju.saju_app"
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
        // 카카오 로그인이 끝나고 앱으로 돌아오는 주소(kakao{네이티브 앱 키}://oauth). 키가 없으면 쓰이지 않는 값.
        val kakaoKey = System.getenv("KAKAO_NATIVE_APP_KEY")?.takeIf { it.isNotBlank() } ?: "disabled"
        manifestPlaceholders["kakaoScheme"] = "kakao$kakaoKey"
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = System.getenv("ANDROID_KEY_ALIAS")?.takeIf { it.isNotBlank() }
                    ?: keyProps.getProperty("keyAlias") ?: "upload"
                keyPassword = System.getenv("ANDROID_KEY_PASSWORD")?.takeIf { it.isNotBlank() }
                    ?: keyProps.getProperty("keyPassword") ?: releaseStorePassword
            }
        }
    }

    if (sideload) {
        sourceSets.getByName("release") {
            manifest.srcFile("src/sideload/AndroidManifest.xml")
            res.srcDirs("src/sideload/res")
        }
    }

    buildTypes {
        release {
            if (hasReleaseKey) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                // 키가 없으면(포크의 PR, 처음 설정 전) 개발용 키로 서명한다. 이 파일은 스토어에 올릴 수 없다.
                logger.warn("출시용 서명 키가 없어 개발용(debug) 키로 서명합니다")
                signingConfig = signingConfigs.getByName("debug")
            }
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

dependencies {
    // MainActivity 의 FileProvider(앱 안 업데이트)
    implementation("androidx.core:core:1.13.1")
}
