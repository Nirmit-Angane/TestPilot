package com.smoothoperator.testpilot

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.SamplerConfig
import java.io.File
import java.util.concurrent.Executors

/**
 * Manages the on-device LiteRT-LM [Engine] lifecycle and inference on a
 * dedicated single-thread background executor.
 */
object LocalLlmManager {

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var engine: Engine? = null

    @Volatile
    private var loadedModelPath: String? = null

    @Volatile
    private var activeBackend: String = "none"

    fun getStatusMap(): HashMap<String, Any?> {
        val currentEngine = engine
        val isLoaded = currentEngine != null && currentEngine.isInitialized()
        return hashMapOf(
            "loaded" to isLoaded,
            "modelPath" to (loadedModelPath ?: ""),
            "backend" to if (isLoaded) activeBackend else "none",
        )
    }

    fun loadModelAsync(
        context: Context,
        modelPath: String,
        onResult: (Result<Map<String, Any?>>) -> Unit,
    ) {
        executor.execute {
            val res = runCatching { loadModelSync(context.applicationContext, modelPath) }
            mainHandler.post { onResult(res) }
        }
    }

    fun unloadModelAsync(onDone: () -> Unit) {
        executor.execute {
            closeEngineLocked()
            mainHandler.post(onDone)
        }
    }

    fun generateTextAsync(
        context: Context,
        modelPath: String?,
        systemPrompt: String,
        userPrompt: String,
        imagePath: String?,
        temperature: Double,
        onResult: (Result<Map<String, Any?>>) -> Unit,
    ) {
        executor.execute {
            val res = runCatching {
                val appCtx = context.applicationContext
                val current = engine
                if ((current == null || !current.isInitialized()) && !modelPath.isNullOrBlank()) {
                    loadModelSync(appCtx, modelPath)
                }
                val activeEngine = engine
                    ?: throw IllegalStateException("No on-device LiteRT-LM model is loaded.")
                if (!activeEngine.isInitialized()) {
                    throw IllegalStateException("LiteRT-LM engine is not initialized.")
                }

                val startMs = System.currentTimeMillis()
                val convConfig = ConversationConfig(
                    systemInstruction = if (systemPrompt.isNotBlank()) {
                        Contents.of(systemPrompt)
                    } else {
                        null
                    },
                    samplerConfig = SamplerConfig(
                        topK = 40,
                        topP = 0.95,
                        temperature = temperature.coerceIn(0.0, 2.0),
                        seed = 42,
                    ),
                )

                val responseText = activeEngine.createConversation(convConfig).use { conversation ->
                    val contents = if (!imagePath.isNullOrBlank() && File(imagePath).exists()) {
                        Contents.of(
                            listOf(
                                Content.ImageFile(imagePath),
                                Content.Text(userPrompt),
                            ),
                        )
                    } else {
                        Contents.of(userPrompt)
                    }
                    val message = conversation.sendMessage(contents)
                    val textParts = message.contents.contents
                        .filterIsInstance<Content.Text>()
                        .joinToString(separator = "") { it.text }
                    textParts.ifBlank { message.contents.toString() }
                }

                val elapsedMs = System.currentTimeMillis() - startMs
                hashMapOf<String, Any?>(
                    "text" to responseText,
                    "backend" to activeBackend,
                    "latencyMs" to elapsedMs,
                )
            }
            mainHandler.post { onResult(res) }
        }
    }

    private fun loadModelSync(context: Context, modelPath: String): Map<String, Any?> {
        val file = File(modelPath)
        if (!file.exists() || file.length() <= 0L) {
            throw IllegalArgumentException("Model file not found at $modelPath")
        }

        val current = engine
        if (current != null && current.isInitialized() && loadedModelPath == file.absolutePath) {
            return getStatusMap()
        }

        closeEngineLocked()

        val cacheDir = context.cacheDir.absolutePath
        var lastError: Throwable? = null

        // Try GPU first, then fall back to CPU (per Engine & AI Design §9.2).
        val attempts = listOf(
            "GPU" to {
                EngineConfig(
                    modelPath = file.absolutePath,
                    backend = Backend.GPU(),
                    visionBackend = Backend.GPU(),
                    maxNumTokens = 2048,
                    cacheDir = cacheDir,
                )
            },
            "GPU (text)" to {
                EngineConfig(
                    modelPath = file.absolutePath,
                    backend = Backend.GPU(),
                    visionBackend = null,
                    maxNumTokens = 2048,
                    cacheDir = cacheDir,
                )
            },
            "CPU" to {
                EngineConfig(
                    modelPath = file.absolutePath,
                    backend = Backend.CPU(),
                    visionBackend = null,
                    maxNumTokens = 2048,
                    cacheDir = cacheDir,
                )
            },
        )

        for ((label, configBuilder) in attempts) {
            try {
                val newEngine = Engine(configBuilder())
                newEngine.initialize()
                engine = newEngine
                loadedModelPath = file.absolutePath
                activeBackend = label
                return getStatusMap()
            } catch (t: Throwable) {
                lastError = t
            }
        }

        throw IllegalStateException(
            "Failed to initialize LiteRT-LM model: ${lastError?.message ?: "unknown error"}",
            lastError,
        )
    }

    private fun closeEngineLocked() {
        try {
            engine?.close()
        } catch (_: Throwable) {
        }
        engine = null
        loadedModelPath = null
        activeBackend = "none"
    }
}
