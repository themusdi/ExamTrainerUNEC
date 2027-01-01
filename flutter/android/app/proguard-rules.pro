# WorkManager (brought in by the Superwall Android SDK) uses Room and
# AndroidX Startup. With Android Gradle Plugin 9, R8 no longer keeps a
# constructor implicitly for a class-only keep rule. Room versions before 2.7
# therefore lose the no-argument constructor of generated RoomDatabase
# implementations and the release app crashes before Flutter starts:
#   Unable to get provider androidx.startup.InitializationProvider:
#   java.lang.NoSuchMethodException: androidx.work.impl.WorkDatabase_Impl.<init> []
# Keep the constructors of all Room database implementations and WorkManager
# input mergers, as Room 2.7's consumer rules do.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class * extends androidx.work.InputMerger { <init>(); }
