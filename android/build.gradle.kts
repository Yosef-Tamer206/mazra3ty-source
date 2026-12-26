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
    project.evaluationDependsOn(":app")

    // A couple of plugins still declare an old compileSdk (the PCM audio
    // player compiles against android-33) and Gradle refuses them now that
    // androidx requires 34+. Lift any such module to 35 instead of forking the
    // plugin. This runs after evaluationDependsOn above, so the extension is
    // ready; calling afterEvaluate here would be too late.
    extensions.findByName("android")?.let { android ->
        runCatching {
            fun finder(vararg names: String, argc: Int) = android.javaClass.methods
                .firstOrNull { it.name in names && it.parameterTypes.size == argc }

            val current = finder("getCompileSdkVersion", "getCompileSdk", argc = 0)
                ?.invoke(android)
                ?.toString() ?: ""
            val number = Regex("(\\d+)").find(current)
                ?.groupValues?.get(1)?.toIntOrNull()
            if (number != null && number < 35) {
                val setter = finder("setCompileSdkVersion", "setCompileSdk", argc = 1)
                if (setter != null) {
                    if (setter.parameterTypes[0] == String::class.java) {
                        setter.invoke(android, "android-35")
                    } else {
                        setter.invoke(android, 35)
                    }
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
