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
        project.afterEvaluate {
            val androidExt = project.extensions.findByName("android")
            if (androidExt != null) {
                try {
                    val getCompileSdk = androidExt.javaClass.methods.firstOrNull {
                        it.name == "getCompileSdkVersion" && it.parameterCount == 0
                    }
                    val curStr = getCompileSdk?.invoke(androidExt)?.toString() ?: ""
                    val cur = curStr.removePrefix("android-").toIntOrNull() ?: 0
                    if (cur < 36) {
                        val setCompileSdk = androidExt.javaClass.methods.firstOrNull {
                            it.name == "setCompileSdk" && it.parameterCount == 1
                        }
                        if (setCompileSdk != null) {
                            setCompileSdk.invoke(androidExt, 36)
                        } else {
                            val setCompileSdkVersion = androidExt.javaClass.methods.firstOrNull {
                                it.name == "compileSdkVersion" &&
                                    it.parameterCount == 1 &&
                                    it.parameterTypes[0] == Int::class.javaPrimitiveType
                            }
                            setCompileSdkVersion?.invoke(androidExt, 36)
                        }
                        println("[smena] Bumped ${project.name} compileSdk from '$curStr' to 36")
                    }
                } catch (e: Exception) {
                    println("[smena] Warn: could not bump compileSdk for ${project.name}: $e")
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
