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
}

// A couple of plugins still declare an old compileSdk (the PCM audio player
// compiles against android-33) and Gradle refuses them now that androidx
// requires 34+. Lift any such module to 35 instead of forking the plugin.
subprojects {
    afterEvaluate {
        val android = extensions.findByName("android") ?: return@afterEvaluate
        runCatching {
            fun find(vararg names: String, argc: Int) = android.javaClass.methods
                .firstOrNull { it.name in names && it.parameterTypes.size == argc }

            val getter = find("getCompileSdkVersion", "getCompileSdk", argc = 0)
                ?: return@runCatching
            val current = getter.invoke(android)?.toString() ?: return@runCatching
            val number = Regex("(\\d+)").find(current)?.groupValues?.get(1)
                ?.toIntOrNull() ?: return@runCatching
            if (number >= 35) return@runCatching

            val setter = find(
                "setCompileSdkVersion",
                "setCompileSdk",
                argc = 1,
            ) ?: return@runCatching
            when (setter.parameterTypes[0]) {
                String::class.java -> setter.invoke(android, "android-35")
                else -> setter.invoke(android, 35)
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
