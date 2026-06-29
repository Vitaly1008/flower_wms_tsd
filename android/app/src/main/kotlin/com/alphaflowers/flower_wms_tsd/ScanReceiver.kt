package com.yourcompany.flower_wms_tsd

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class ScanReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "ScanReceiver"
        var onBarcodeScanned: ((String) -> Unit)? = null
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        Log.d(TAG, "📡 Received: $action")
        
        if (action == "com.urovo.scanner.ACTION_BARCODE_RESULT" ||
            action == "com.urovo.scanner.ACTION_SCAN_RESULT") {
            
            val barcode = intent.getStringExtra("barcode") 
                ?: intent.getStringExtra("data")
                ?: intent.getStringExtra("SCAN_RESULT")
            
            if (!barcode.isNullOrEmpty()) {
                Log.d(TAG, "✅ Barcode: $barcode")
                onBarcodeScanned?.invoke(barcode)
            }
        }
    }
}