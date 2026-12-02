allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    if (project.name != "app") {
        afterEvaluate {
            val androidExt = extensions.findByName("android")
            if (androidExt != null) {
                try {
                    androidExt.javaClass
                        .getMethod("setCompileSdk", Int::class.javaObjectType)
                        .invoke(androidExt, 36)
                } catch (_: Exception) {
                    try {
                        androidExt.javaClass
                            .getMethod("compileSdkVersion", Int::class.javaPrimitiveType)
                            .invoke(androidExt, 36)
                    } catch (_: Exception) {
                    }
                }
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
