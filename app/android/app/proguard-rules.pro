# ONNX Runtime's native library finds its Java classes by name (JNI): R8 must
# not rename or remove them, or the app aborts as soon as the model loads.
-keep class ai.onnxruntime.** { *; }
-keep class com.masicai.flutteronnxruntime.** { *; }

# The recorder plugin (Bluetooth SCO, audio device callbacks).
-keep class com.llfbandit.record.** { *; }
