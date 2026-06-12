package com.example.face_rehab_mobile

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.os.Handler
import android.os.Looper
import androidx.exifinterface.media.ExifInterface
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.pytorch.IValue
import org.pytorch.LiteModuleLoader
import org.pytorch.Module
import org.pytorch.Tensor
import java.io.ByteArrayInputStream
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val screeningExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var screeningModel: OnDeviceScreeningModel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "face_rehab_mobile/screening_model",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "analyze" -> {
                    val imageBytes = call.argument<ByteArray>("image")
                    if (imageBytes == null || imageBytes.isEmpty()) {
                        result.error("INVALID_IMAGE", "image bytes are required", null)
                        return@setMethodCallHandler
                    }

                    screeningExecutor.execute {
                        try {
                            val model = screeningModel ?: OnDeviceScreeningModel(
                                assetFilePath("screening_efficientnet_b0.ptl"),
                            ).also { screeningModel = it }
                            val response = model.analyze(imageBytes)
                            mainHandler.post { result.success(response) }
                        } catch (error: Throwable) {
                            mainHandler.post {
                                result.error(
                                    "SCREENING_LOCAL_ERROR",
                                    error.message ?: "on-device screening failed",
                                    null,
                                )
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        screeningExecutor.shutdown()
        super.onDestroy()
    }

    private fun assetFilePath(assetName: String): String {
        val file = File(filesDir, assetName)
        if (file.exists() && file.length() > 0) {
            return file.absolutePath
        }

        assets.open(assetName).use { input ->
            FileOutputStream(file).use { output ->
                input.copyTo(output)
            }
        }
        return file.absolutePath
    }
}

private class OnDeviceScreeningModel(modelPath: String) {
    private val module: Module = LiteModuleLoader.load(modelPath)

    fun analyze(imageBytes: ByteArray): Map<String, Any> {
        val bitmap = decodeAndOrient(imageBytes)
        val scaled = Bitmap.createScaledBitmap(bitmap, INPUT_SIZE, INPUT_SIZE, true)
        if (scaled !== bitmap) {
            bitmap.recycle()
        }

        val input = preprocess(scaled)
        scaled.recycle()

        val tensor = Tensor.fromBlob(input, longArrayOf(1, 3, INPUT_SIZE.toLong(), INPUT_SIZE.toLong()))
        val logits = module.forward(IValue.from(tensor)).toTensor().dataAsFloatArray
        if (logits.size < 2) {
            throw IllegalStateException("Unexpected screening model output")
        }

        val probs = softmax(logits[0], logits[1])
        val probNormal = probs.first
        val probPatient = probs.second
        val label = if (probPatient >= THRESHOLD) "patient" else "normal"
        val confidence = if (label == "patient") probPatient else probNormal
        val labelKo = if (label == "patient") "안면마비 의심 소견" else "정상 소견"
        val advice = if (label == "patient") {
            "안면마비 의심 모델 점수가 기준치를 넘었습니다. 이비인후과/신경과 전문의 평가를 권합니다."
        } else {
            "현재 사진의 안면마비 의심 모델 점수는 기준치 미만입니다. 증상이 지속되면 진료를 받으세요."
        }

        return mapOf(
            "available" to true,
            "is_stub" to false,
            "model_version" to "efficientnet_b0_binary_mobile_v2_fp_guard",
            "threshold" to THRESHOLD,
            "label" to label,
            "label_ko" to labelKo,
            "prob_patient" to round4(probPatient),
            "prob_normal" to round4(probNormal),
            "confidence" to round4(confidence),
            "advice" to advice,
            "disclaimer" to DISCLAIMER,
        )
    }

    private fun decodeAndOrient(imageBytes: ByteArray): Bitmap {
        val decoded = BitmapFactory.decodeByteArray(imageBytes, 0, imageBytes.size)
            ?: throw IllegalArgumentException("invalid image")

        val orientation = try {
            ExifInterface(ByteArrayInputStream(imageBytes)).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            )
        } catch (_: Throwable) {
            ExifInterface.ORIENTATION_NORMAL
        }

        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.preScale(-1f, 1f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.preScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.postRotate(90f)
                matrix.preScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.postRotate(270f)
                matrix.preScale(-1f, 1f)
            }
        }

        if (matrix.isIdentity) {
            return decoded
        }

        val oriented = Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
        decoded.recycle()
        return oriented
    }

    private fun preprocess(bitmap: Bitmap): FloatArray {
        val pixelCount = INPUT_SIZE * INPUT_SIZE
        val pixels = IntArray(pixelCount)
        bitmap.getPixels(pixels, 0, INPUT_SIZE, 0, 0, INPUT_SIZE, INPUT_SIZE)

        val input = FloatArray(3 * pixelCount)
        for (i in 0 until pixelCount) {
            val pixel = pixels[i]
            val r = ((pixel shr 16) and 0xFF) / 255.0f
            val g = ((pixel shr 8) and 0xFF) / 255.0f
            val b = (pixel and 0xFF) / 255.0f
            input[i] = (r - IMAGENET_MEAN[0]) / IMAGENET_STD[0]
            input[pixelCount + i] = (g - IMAGENET_MEAN[1]) / IMAGENET_STD[1]
            input[2 * pixelCount + i] = (b - IMAGENET_MEAN[2]) / IMAGENET_STD[2]
        }
        return input
    }

    private fun softmax(normalLogit: Float, patientLogit: Float): Pair<Double, Double> {
        val max = maxOf(normalLogit, patientLogit)
        val normalExp = kotlin.math.exp((normalLogit - max).toDouble())
        val patientExp = kotlin.math.exp((patientLogit - max).toDouble())
        val sum = normalExp + patientExp
        return Pair(normalExp / sum, patientExp / sum)
    }

    private fun round4(value: Double): Double {
        return kotlin.math.round(value * 10000.0) / 10000.0
    }

    companion object {
        private const val INPUT_SIZE = 224
        private const val THRESHOLD = 0.82
        private val IMAGENET_MEAN = floatArrayOf(0.485f, 0.456f, 0.406f)
        private val IMAGENET_STD = floatArrayOf(0.229f, 0.224f, 0.225f)
        private const val DISCLAIMER =
            "본 결과는 단일 사진 기반 보조 선별 정보이며 의학적 진단이 아닙니다. " +
                "조명·배경·각도·화질에 따라 정확도가 달라질 수 있으므로, 증상이 있으면 반드시 의료진의 평가를 받으세요."
    }
}
