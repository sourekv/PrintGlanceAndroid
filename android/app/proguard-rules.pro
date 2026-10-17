# shared_preferences_android 2.5.0 and newer talk to the Android side through
# package:jni, which looks these Kotlin classes up by name. R8 renames them in
# release builds and the first SharedPreferences call fails with
# java.lang.NoSuchMethodError (the app stays on the black start screen).
# The six rules below are the workaround proposed in
# https://github.com/dart-lang/native/issues/3732 (open when this file was
# written). They can be removed once package:jni ships them itself; check with a
# release build on a phone.
-keep class kotlin.Unit { *; }
-keep class kotlin.Result { *; }
-keep class kotlin.Result$Failure { *; }
-keep class kotlin.coroutines.Continuation { *; }
-keep class kotlin.coroutines.intrinsics.CoroutineSingletons { *; }
-keep class kotlin.coroutines.intrinsics.IntrinsicsKt { *; }
