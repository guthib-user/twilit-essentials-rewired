// Use the same SDL device identity that Dusklight uses for its controller files.
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
public static class RewiredPad {
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    public static extern bool SetDllDirectory(string path);
    [DllImport("SDL3.dll", CallingConvention=CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] static extern bool SDL_Init(uint flags);
    [DllImport("SDL3.dll", CallingConvention=CallingConvention.Cdecl)] static extern IntPtr SDL_GetGamepads(out int count);
    [DllImport("SDL3.dll", CallingConvention=CallingConvention.Cdecl)] static extern IntPtr SDL_OpenGamepad(uint id);
    [DllImport("SDL3.dll", CallingConvention=CallingConvention.Cdecl)] static extern IntPtr SDL_GetGamepadName(IntPtr pad);
    [DllImport("SDL3.dll", CallingConvention=CallingConvention.Cdecl)] static extern ushort SDL_GetGamepadVendor(IntPtr pad);
    [DllImport("SDL3.dll", CallingConvention=CallingConvention.Cdecl)] static extern ushort SDL_GetGamepadProduct(IntPtr pad);
    [DllImport("SDL3.dll", CallingConvention=CallingConvention.Cdecl)] static extern void SDL_CloseGamepad(IntPtr pad);
    [DllImport("SDL3.dll", CallingConvention=CallingConvention.Cdecl)] static extern void SDL_free(IntPtr ptr);
    [DllImport("SDL3.dll", CallingConvention=CallingConvention.Cdecl)] static extern void SDL_Quit();
    public static void Prepare(string runtime, string profile, string preset) {
        if (!SetDllDirectory(runtime)) throw new IOException("Could not open the controller library.");
        try {
            if (!SDL_Init(0x2000)) return; // SDL_INIT_GAMEPAD
            try {
                int count;
                var ids = SDL_GetGamepads(out count);
                try {
                    for (int i=0; ids!=IntPtr.Zero && i<count; ++i) {
                        var pad = SDL_OpenGamepad((uint)Marshal.ReadInt32(ids,4*i));
                        if (pad==IntPtr.Zero) continue;
                        try {
                            var text=SDL_GetGamepadName(pad);
                            if (text==IntPtr.Zero) continue;
                            int length=0;
                            while (Marshal.ReadByte(text,length)!=0) ++length;
                            byte[] bytes=new byte[length];
                            Marshal.Copy(text,bytes,0,length);
                            var name=Encoding.UTF8.GetString(bytes);
                            if (name.Length==0 || name.IndexOfAny(Path.GetInvalidFileNameChars())>=0) continue;
                            var file=Path.Combine(profile,String.Format("{0}_{1:X4}_{2:X4}.controller",
                                name,SDL_GetGamepadVendor(pad),SDL_GetGamepadProduct(pad)));
                            if (!File.Exists(file)) File.Copy(preset,file);
                        } finally { SDL_CloseGamepad(pad); }
                    }
                } finally { SDL_free(ids); }
            } finally { SDL_Quit(); }
        } finally { SetDllDirectory(null); }
    }
}
