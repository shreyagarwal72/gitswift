package __PKG__;

import android.os.ParcelFileDescriptor;

interface IShizukuInstaller {
    // "Success", or the error text from the package manager.
    String install(in ParcelFileDescriptor apk, long size, String installer, int userId) = 1;
    // Fixed transaction code that Shizuku uses to stop the service.
    void destroy() = 16777114;
}
