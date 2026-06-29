package com.alphaflowers.flower_wms_tsd

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.urovo.scanner"
        private const val TAG = "UrovoScanner"
        
        var instance: MainActivity? = null
    }

    private var methodChannel: MethodChannel? = null
    private var scanReceiver: BroadcastReceiver? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        instance = this
        Log.d(TAG, "✅ MainActivity onCreate")
        
        registerScanReceiver()
        enableDataWedge()
    }

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        Log.d(TAG, "🔵 Configuring Flutter Engine")
        
        methodChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, 
            CHANNEL
        )
        
        methodChannel?.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "activateScanner" -> {
                        Log.d(TAG, "Activate scanner called")
                        enableDataWedge()
                        result.success(true)
                    }
                    "deactivateScanner" -> {
                        Log.d(TAG, "Deactivate scanner called")
                        result.success(true)
                    }
                    "checkScannerStatus" -> {
                        val isActive = scanReceiver != null
                        Log.d(TAG, "Scanner status: $isActive")
                        result.success(isActive)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                Log.e(TAG, "❌ Error: ${e.message}")
                result.error("ERROR", e.message, null)
            }
        }

        Log.d(TAG, "✅ Flutter Engine configured")
    }

    private fun enableDataWedge() {
        try {
            Log.d(TAG, "🔵 Enabling DataWedge...")
            
            val intent = Intent("com.symbol.datawedge.api.ACTION_SET_CONFIG")
            intent.putExtra("com.symbol.datawedge.api.EXTRA_CONFIG", """
                {
                    "MAIN_SCANNER": {
                        "SCANNER_ENABLED": true
                    }
                }
            """.trimIndent())
            sendBroadcast(intent)
            Log.d(TAG, "✅ DataWedge enable command sent")
            
        } catch (e: Exception) {
            Log.e(TAG, "❌ Error enabling DataWedge: ${e.message}")
        }
    }

    // ⭐⭐⭐ ОЧИСТКА ШТРИХКОДА ОТ ВСЕХ ПРЕФИКСОВ ⭐⭐⭐
    private fun cleanBarcode(raw: String): String {
        Log.d(TAG, "🔧 Очистка штрихкода: '$raw'")
        Log.d(TAG, "🔧 Длина: ${raw.length}")
        Log.d(TAG, "🔧 Коды символов: ${raw.map { it.code }.joinToString(", ")}")
        
        var cleaned = raw
        
        // 1. Удаляем все возможные префиксы
        val prefixes = listOf(
            "] ",    // Urovo RT40 через DataWedge (с пробелом)
            "]",     // Просто префикс
            "\\",    // Экранирование
            "/",     // Слеш
            "--",    // Двойной минус
            "??",    // Ошибка
            "�",     // Битый символ
            "\u001B", // Escape
            "\u001D", // Group separator
            "\u001E", // Record separator
            "\u001F", // Unit separator
            "\u0000", // Null
        )
        
        for (prefix in prefixes) {
            while (cleaned.startsWith(prefix)) {
                cleaned = cleaned.substring(prefix.length)
                Log.d(TAG, "  ✅ Удален префикс '$prefix'")
            }
        }
        
        // 2. Удаляем все управляющие символы (0x00-0x1F, 0x7F)
        cleaned = cleaned.replace(Regex("[\\x00-\\x1F\\x7F]"), "")
        Log.d(TAG, "  ✅ Удалены управляющие символы")
        
        // 3. Удаляем пробелы в начале и конце
        cleaned = cleaned.trim()
        Log.d(TAG, "  ✅ Удалены пробелы")
        
        // 4. Удаляем непечатаемые символы
        cleaned = cleaned.replace(Regex("[^\\p{Print}]"), "")
        Log.d(TAG, "  ✅ Удалены непечатаемые символы")
        
        // 5. Если после очистки строка пустая, но raw не пустой - пробуем взять только цифры и буквы
        if (cleaned.isEmpty() && raw.isNotEmpty()) {
            cleaned = raw.replace(Regex("[^A-Za-z0-9\\-]"), "")
            Log.d(TAG, "  ✅ Извлечены только буквы, цифры и дефисы: '$cleaned'")
        }
        
        Log.d(TAG, "✅ Очищенный штрихкод: '$cleaned'")
        Log.d(TAG, "✅ Длина после очистки: ${cleaned.length}")
        return cleaned
    }

    private fun registerScanReceiver() {
        if (scanReceiver != null) {
            Log.d(TAG, "Receiver already registered")
            return
        }
        
        try {
            Log.d(TAG, "🔵 Регистрация BroadcastReceiver...")
            
            scanReceiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context, intent: Intent) {
                    val action = intent.action
                    Log.d(TAG, "========================================")
                    Log.d(TAG, "📡 Intent: $action")
                    
                    // 👇 ВЫВОДИМ ВСЕ ДАННЫЕ ИЗ INTENT
                    val extras = intent.extras
                    if (extras != null) {
                        Log.d(TAG, "📋 Все данные Intent (${extras.size()} ключей):")
                        for (key in extras.keySet()) {
                            val value = extras.get(key)
                            Log.d(TAG, "  🔑 $key = $value")
                        }
                    } else {
                        Log.d(TAG, "⚠️ Нет дополнительных данных в Intent")
                    }
                    
                    var barcode: String? = null
                    var source = "unknown"
                    
                    // Пробуем разные ключи в зависимости от action
                    when (action) {
                        "com.symbol.datawedge.api.ACTION_BARCODE" -> {
                            // DataWedge
                            barcode = intent.getStringExtra("com.ubx.datawedge.data_string")
                            if (barcode != null) source = "com.ubx.datawedge.data_string"
                            
                            if (barcode == null) {
                                barcode = intent.getStringExtra("barcode_string")
                                if (barcode != null) source = "barcode_string"
                            }
                            
                            if (barcode == null) {
                                barcode = intent.getStringExtra("data")
                                if (barcode != null) source = "data"
                            }
                            
                            if (barcode == null) {
                                barcode = intent.getStringExtra("barcode")
                                if (barcode != null) source = "barcode"
                            }
                            
                            if (barcode == null) {
                                try {
                                    val rawData = intent.getByteArrayExtra("com.ubx.datawedge.data_raw")
                                    if (rawData != null && rawData.isNotEmpty()) {
                                        barcode = String(rawData, Charsets.UTF_8)
                                        source = "com.ubx.datawedge.data_raw (bytes: ${rawData.joinToString { it.toString(16) }})"
                                    }
                                } catch (e: Exception) {
                                    Log.d(TAG, "  ❌ Ошибка чтения data_raw: ${e.message}")
                                }
                            }
                        }
                        "com.urovo.scanner.ACTION_BARCODE_RESULT",
                        "com.urovo.scanner.ACTION_SCAN_RESULT" -> {
                            // Urovo native
                            barcode = intent.getStringExtra("barcode")
                            if (barcode != null) source = "barcode"
                            
                            if (barcode == null) {
                                barcode = intent.getStringExtra("data")
                                if (barcode != null) source = "data"
                            }
                            
                            if (barcode == null) {
                                barcode = intent.getStringExtra("SCAN_RESULT")
                                if (barcode != null) source = "SCAN_RESULT"
                            }
                        }
                        "android.intent.action.VIEW" -> {
                            barcode = intent.dataString
                            if (barcode != null) source = "dataString"
                        }
                    }
                    
                    // Если все еще null - пробуем все возможные ключи
                    if (barcode == null || barcode.isEmpty()) {
                        barcode = extractBarcode(intent)
                        if (barcode != null) source = "extractBarcode"
                    }
                    
                    Log.d(TAG, "📥 Источник: $source")
                    Log.d(TAG, "📥 Сырой штрихкод: '$barcode'")
                    
                    if (barcode != null && barcode.isNotEmpty()) {
                        // ⭐⭐⭐ ОБЯЗАТЕЛЬНО ОЧИЩАЕМ ⭐⭐⭐
                        val cleanedBarcode = cleanBarcode(barcode)
                        Log.d(TAG, "📤 Отправка во Flutter: '$cleanedBarcode'")
                        sendBarcodeToFlutter(cleanedBarcode)
                    } else {
                        Log.d(TAG, "⚠️ Штрихкод не найден в Intent")
                    }
                    Log.d(TAG, "========================================")
                }
            }

            val filter = IntentFilter().apply {
                // DataWedge
                addAction("com.symbol.datawedge.api.RESULT_ACTION")
                addAction("com.symbol.datawedge.api.ACTION_BARCODE")
                
                // Urovo native
                addAction("com.urovo.scanner.ACTION_BARCODE_RESULT")
                addAction("com.urovo.scanner.ACTION_SCAN_RESULT")
                
                // Android scanner
                addAction("com.android.scanner.ACTION_SCAN")
                addAction("com.urovo.scanservice.ACTION_SCAN")
                
                // Intent
                addAction("android.intent.action.VIEW")
                
                // RSCore
                addAction("rs.core.hw.Barcode")
                addAction("rs.core.hw.ScanResult")
                
                // Дополнительные
                addAction("com.urovo.SCAN_RESULT")
                addAction("com.urovo.scanner.ACTION_SCAN_RESULT")
            }

            registerReceiver(scanReceiver, filter)
            Log.d(TAG, "✅ BroadcastReceiver зарегистрирован")
            
        } catch (e: Exception) {
            Log.e(TAG, "❌ Ошибка регистрации: ${e.message}")
            e.printStackTrace()
        }
    }

    private fun extractBarcode(intent: Intent): String? {
        val keys = listOf(
            // DataWedge Urovo
            "com.ubx.datawedge.data_string",
            "barcode_string",
            "com.ubx.datawedge.data_raw",
            "com.ubx.datawedge.barcode_id",
            // Стандартные
            "barcode", "data", "code", "scanData", 
            "SCAN_RESULT", "BARCODE", "value", "text",
            "result", "scan_result", "scan_data",
            "content", "string", "scandata",
            "extra_scan_result", "scan_code",
            "com.symbol.datawedge.api.EXTRA_BARCODE",
            "com.urovo.scanner.SCAN_RESULT",
            "com.urovo.scanner.RESULT_DATA"
        )
        
        for (key in keys) {
            try {
                val value = intent.getStringExtra(key)
                if (!value.isNullOrEmpty()) {
                    Log.d(TAG, "  📦 Найден штрихкод в [$key]: $value")
                    return value
                }
            } catch (e: Exception) {
                // Игнорируем
            }
            
            try {
                val bytes = intent.getByteArrayExtra(key)
                if (bytes != null && bytes.isNotEmpty()) {
                    val value = String(bytes, Charsets.UTF_8)
                    if (value.isNotEmpty()) {
                        Log.d(TAG, "  📦 Найден штрихкод в byte[$key]: $value")
                        return value
                    }
                }
            } catch (e: Exception) {
                // Игнорируем
            }
        }
        
        return null
    }

    private fun unregisterScanReceiver() {
        try {
            scanReceiver?.let {
                unregisterReceiver(it)
                scanReceiver = null
                Log.d(TAG, "✅ BroadcastReceiver unregistered")
            }
        } catch (e: Exception) {
            Log.e(TAG, "❌ Error unregistering receiver: ${e.message}")
        }
    }

    private fun sendBarcodeToFlutter(barcode: String) {
        mainHandler.post {
            try {
                methodChannel?.invokeMethod("onBarcodeScanned", barcode)
                Log.d(TAG, "✅ Отправлено во Flutter: $barcode")
            } catch (e: Exception) {
                Log.e(TAG, "❌ Ошибка отправки во Flutter: ${e.message}")
            }
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        instance = null
        unregisterScanReceiver()
        mainHandler.removeCallbacksAndMessages(null)
        Log.d(TAG, "🔄 Activity destroyed")
    }
}