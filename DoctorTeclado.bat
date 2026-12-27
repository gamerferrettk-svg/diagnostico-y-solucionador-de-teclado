//>nul 2>nul||@goto :batch
/*
:batch
@echo off
setlocal
cls
title Doctor Teclado
set "DIR=%LOCALAPPDATA%\DoctorTeclado"
if "%LOCALAPPDATA%"=="" set "DIR=%APPDATA%\DoctorTeclado"
if not exist "%DIR%" mkdir "%DIR%"
set "CSC=%WINDIR%\Microsoft.NET\Framework\v3.5\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" goto :sinnet
echo.
echo   Preparando Doctor Teclado, espera unos segundos...
set "REFS=/r:System.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:System.Management.dll"
"%CSC%" /nologo /codepage:65001 /nowarn:1668 /optimize /target:exe %REFS% /out:"%DIR%\DoctorTeclado.exe" "%~f0" > "%DIR%\compilar.log" 2>&1
if errorlevel 1 goto :error
"%CSC%" /nologo /codepage:65001 /nowarn:1668 /optimize /define:FILTRO /target:winexe %REFS% /out:"%DIR%\FiltroNuevo.exe" "%~f0" >> "%DIR%\compilar.log" 2>&1
if errorlevel 1 goto :error
start "Doctor Teclado" "%DIR%\DoctorTeclado.exe"
exit /b 0
:sinnet
echo.
echo   Falta .NET Framework 3.5. En Windows 7 se activa asi:
echo   Panel de control - Programas - Activar o desactivar las caracteristicas
echo   de Windows - marca "Microsoft .NET Framework 3.5.1" - Aceptar.
echo.
pause
exit /b 1
:error
echo.
echo   No se pudo preparar el programa. Si ya lo tienes abierto, cierralo primero.
echo   Detalle del error:
echo.
type "%DIR%\compilar.log"
echo.
pause
exit /b 1
*/
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Management;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

// ===================================================================
//  LLAMADAS A WINDOWS
// ===================================================================
static class Win
{
    public delegate IntPtr HookProc(int code, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct KBDLL { public uint vk, scan, flags, time; public IntPtr extra; }
    [StructLayout(LayoutKind.Sequential)]
    public struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam, lParam; public uint time; public int x, y; }
    [StructLayout(LayoutKind.Explicit, Size = 20)]
    public struct INPUT_RECORD
    {
        [FieldOffset(0)] public ushort type;
        [FieldOffset(4)] public int keyDown;
        [FieldOffset(10)] public ushort vk;
        [FieldOffset(14)] public ushort ch;
        [FieldOffset(4)] public short mx;
        [FieldOffset(6)] public short my;
        [FieldOffset(8)] public uint buttons;
        [FieldOffset(16)] public uint mflags;
    }
    [StructLayout(LayoutKind.Sequential)]
    public struct ACC2 { public uint size, flags; }
    [StructLayout(LayoutKind.Sequential)]
    public struct FILTERKEYS { public uint size, flags, wait, delay, repeat, bounce; }
    [StructLayout(LayoutKind.Sequential)]
    public struct DEVINFO { public int size; public Guid cls; public uint inst; public IntPtr reserved; }

    [DllImport("user32.dll", SetLastError = true)] public static extern IntPtr SetWindowsHookEx(int id, HookProc p, IntPtr mod, uint thread);
    [DllImport("user32.dll")] public static extern bool UnhookWindowsHookEx(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr CallNextHookEx(IntPtr h, int code, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern int GetMessage(out MSG m, IntPtr h, uint a, uint b);
    [DllImport("user32.dll")] public static extern bool PostThreadMessage(uint tid, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vk);
    [DllImport("user32.dll")] public static extern short GetKeyState(int vk);
    [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern IntPtr LoadKeyboardLayout(string id, uint flags);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", SetLastError = true)] public static extern bool SpiInt(uint a, uint p, IntPtr v, uint f);
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", SetLastError = true)] public static extern bool SpiAcc(uint a, uint p, ref ACC2 v, uint f);
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", SetLastError = true)] public static extern bool SpiFilter(uint a, uint p, ref FILTERKEYS v, uint f);
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfoW", SetLastError = true)] public static extern bool SpiPtr(uint a, uint p, ref IntPtr v, uint f);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr GetModuleHandle(string n);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n);
    [DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint m);
    [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);
    [DllImport("kernel32.dll")] public static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint n);
    [DllImport("kernel32.dll", EntryPoint = "ReadConsoleInputW")] public static extern bool ReadConsoleInput(IntPtr h, out INPUT_RECORD r, uint n, out uint read);
    [DllImport("kernel32.dll")] public static extern bool FlushConsoleInputBuffer(IntPtr h);
    [DllImport("setupapi.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern IntPtr SetupDiGetClassDevs(ref Guid g, string e, IntPtr w, uint f);
    [DllImport("setupapi.dll", SetLastError = true)] public static extern bool SetupDiEnumDeviceInfo(IntPtr h, uint i, ref DEVINFO d);
    [DllImport("setupapi.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool SetupDiGetDeviceInstanceId(IntPtr h, ref DEVINFO d, StringBuilder b, int n, out int need);
    [DllImport("setupapi.dll", SetLastError = true)] public static extern bool SetupDiCallClassInstaller(uint fn, IntPtr h, ref DEVINFO d);
    [DllImport("setupapi.dll")] public static extern bool SetupDiDestroyDeviceInfoList(IntPtr h);
    [DllImport("cfgmgr32.dll", CharSet = CharSet.Unicode)] public static extern int CM_Locate_DevNodeW(out uint dn, string id, uint f);
    [DllImport("cfgmgr32.dll")] public static extern int CM_Reenumerate_DevNode(uint dn, uint f);
    [DllImport("newdev.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool UpdateDriverForPlugAndPlayDevicesW(IntPtr w, string hwid, string inf, uint f, out bool reboot);

    public static bool Es { get { return Environment.OSVersion.Platform == PlatformID.Win32NT; } }
}

// ===================================================================
//  TECLAS
// ===================================================================
class Tecla
{
    public int X, Fila, W, Id; public string Txt;
    public Tecla(int x, int fila, int w, string t, int id) { X = x; Fila = fila; W = w; Txt = t; Id = id; }
}

static class Teclas
{
    public static readonly List<Tecla> Todas = Crear();

    // spec: "texto,ancho,codigoHex texto,ancho,codigo ..."; "_" = hueco
    static void Fila(List<Tecla> l, int fila, int x, string spec)
    {
        foreach (string s in spec.Split(' '))
        {
            string[] p = s.Split('~');
            int w = int.Parse(p[1]);
            if (p[0] != "_") l.Add(new Tecla(x, fila, w, p[0], Convert.ToInt32(p[2], 16)));
            x += w;
        }
    }
    static List<Tecla> Crear()
    {
        List<Tecla> l = new List<Tecla>();
        Fila(l, 0, 0, "Esc~4~01 _~4 F1~4~3B F2~4~3C F3~4~3D F4~4~3E _~2 F5~4~3F F6~4~40 F7~4~41 F8~4~42 _~2 F9~4~43 F10~4~44 F11~4~57 F12~4~58");
        Fila(l, 1, 0, "|~4~29 1~4~02 2~4~03 3~4~04 4~4~05 5~4~06 6~4~07 7~4~08 8~4~09 9~4~0A 0~4~0B '~4~0C ¿~4~0D Borrar~8~0E");
        Fila(l, 2, 0, "Tab~6~0F Q~4~10 W~4~11 E~4~12 R~4~13 T~4~14 Y~4~15 U~4~16 I~4~17 O~4~18 P~4~19 ´~4~1A +~4~1B Enter~6~1C");
        Fila(l, 3, 0, "Mayus~7~3A A~4~1E S~4~1F D~4~20 F~4~21 G~4~22 H~4~23 J~4~24 K~4~25 L~4~26 Ñ~4~27 {~4~28 }~5~2B");
        Fila(l, 4, 0, "Shift~6~2A <~4~56 Z~4~2C X~4~2D C~4~2E V~4~2F B~4~30 N~4~31 M~4~32 ,~4~33 .~4~34 -~4~35 Shift~10~36");
        Fila(l, 5, 0, "Ctrl~6~1D Win~5~E05B Alt~5~38 Espacio~23~39 AltGr~6~E038 Win~5~E05C Menu~5~E05D Ctrl~5~E01D");
        Fila(l, 0, 62, "Imp~4~E037 Blq~4~46 Pau~4~E11D");
        Fila(l, 1, 62, "Ins~4~E052 Ini~4~E047 RPg~4~E049");
        Fila(l, 2, 62, "Sup~4~E053 Fin~4~E04F APg~4~E051");
        Fila(l, 4, 62, "_~4 ^~4~E048");
        Fila(l, 5, 62, "<-~4~E04B v~4~E050 ->~4~E04D");
        Fila(l, 1, 76, "Num~4~45 /~4~E035 *~4~37 -~4~4A");
        Fila(l, 2, 76, "7~4~47 8~4~48 9~4~49 +~4~4E");
        Fila(l, 3, 76, "4~4~4B 5~4~4C 6~4~4D");
        Fila(l, 4, 76, "1~4~4F 2~4~50 3~4~51 Ent~4~E01C");
        Fila(l, 5, 76, "0~8~52 .~4~53");
        return l;
    }
    public static string Nombre(int id)
    {
        foreach (Tecla t in Todas) if (t.Id == id)
            {
                string n = t.Txt == "^" ? "Arriba" : t.Txt == "v" ? "Abajo" : t.Txt == "<-" ? "Izquierda" : t.Txt == "->" ? "Derecha" : t.Txt;
                if (t.X >= 76) n += " (numérico)";
                if (id == 0x2A || id == 0x1D || id == 0xE05B) n += " izquierdo";
                if (id == 0x36 || id == 0xE01D || id == 0xE05C) n += " derecho";
                return n;
            }
        return "código " + id.ToString("X");
    }
    // Convierte lo que da Windows en un código único por tecla. -1 = evento falso (AltGr manda un Ctrl fantasma)
    public static int Normalizar(uint vk, uint scan, uint flags)
    {
        if (scan > 0xFF) return -1;
        if (vk == 0x90) return 0x45;
        if (vk == 0x13) return 0xE11D;
        if (vk == 0xA1) return 0x36;
        if (vk == 0x2C) return 0xE037;
        if (scan == 0) return 0x10000 + (int)vk;
        return (flags & 1) != 0 ? 0xE000 | (int)scan : (int)scan;
    }
}

// Decide si una pulsación es un rebote del contacto (doble letra)
class AntiRebote
{
    public int Ms = 40;
    public Dictionary<int, bool> Bloqueadas = new Dictionary<int, bool>();
    public Dictionary<int, int> Cuenta = new Dictionary<int, int>();
    Dictionary<int, uint> soltada = new Dictionary<int, uint>();
    Dictionary<int, bool> abajo = new Dictionary<int, bool>();
    Dictionary<int, bool> tragada = new Dictionary<int, bool>();

    public bool Tragar(int id, bool baja, uint t)
    {
        if (Bloqueadas.ContainsKey(id)) return baja;   // soltar siempre pasa, para que no quede pegada
        if (baja)
        {
            bool ya = abajo.ContainsKey(id);
            abajo[id] = true;
            uint u;
            bool cerca = soltada.TryGetValue(id, out u) && unchecked(t - u) < (uint)Ms;
            if (!ya && cerca)
            {
                tragada[id] = true;
                int n; Cuenta.TryGetValue(id, out n); Cuenta[id] = n + 1;
                return true;
            }
            if (tragada.ContainsKey(id))
            {
                if (cerca) return true;
                tragada.Remove(id);      // la siguen apretando: ya es una pulsación real
            }
            return false;
        }
        abajo.Remove(id);
        soltada[id] = t;
        return tragada.Remove(id);
    }
}

// ===================================================================
//  CONFIGURACION Y RESPALDO
// ===================================================================
static class Datos
{
    public static string Dir
    {
        get
        {
            string d = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "DoctorTeclado");
            if (!Directory.Exists(d)) Directory.CreateDirectory(d);
            return d;
        }
    }
    public static string Cfg { get { return Path.Combine(Dir, "filtro.txt"); } }

    public static void LeerCfg(AntiRebote a)
    {
        int ms = 40;
        Dictionary<int, bool> b = new Dictionary<int, bool>();
        if (File.Exists(Cfg))
            foreach (string l in File.ReadAllLines(Cfg))
            {
                string[] p = l.Split('=');
                if (p.Length != 2) continue;
                try
                {
                    if (p[0] == "ms") ms = Math.Max(5, Math.Min(150, int.Parse(p[1])));
                    if (p[0] == "bloquear") b[Convert.ToInt32(p[1], 16)] = true;
                }
                catch (FormatException) { }
            }
        a.Ms = ms; a.Bloqueadas = b;
    }
    public static void GuardarCfg(AntiRebote a)
    {
        List<string> l = new List<string>();
        l.Add("ms=" + a.Ms);
        foreach (int k in a.Bloqueadas.Keys) l.Add("bloquear=" + k.ToString("X"));
        File.WriteAllLines(Cfg, l.ToArray());
    }
}

// Todo cambio al registro pasa por aquí: primero guarda el valor original y luego escribe.
static class Reg
{
    public static string Archivo { get { return Path.Combine(Datos.Dir, "respaldo.txt"); } }

    static RegistryKey Raiz(string h) { return h == "HKCU" ? Registry.CurrentUser : Registry.LocalMachine; }

    public static object Leer(string h, string ruta, string nombre)
    {
        try
        {
            using (RegistryKey k = Raiz(h).OpenSubKey(ruta))
                return k == null ? null : k.GetValue(nombre, null, RegistryValueOptions.DoNotExpandEnvironmentNames);
        }
        catch (Exception) { return null; }
    }
    public static string[] Lista(string h, string ruta, string nombre)
    {
        object o = Leer(h, ruta, nombre);
        if (o is string[]) return (string[])o;
        if (o is string) return new string[] { (string)o };
        return new string[0];
    }
    static string B64(string s) { return Convert.ToBase64String(Encoding.UTF8.GetBytes(s)); }
    static string UnB64(string s) { return Encoding.UTF8.GetString(Convert.FromBase64String(s)); }

    static void Respaldar(string h, string ruta, string nombre)
    {
        string clave = h + "|" + ruta + "|" + nombre + "|";
        if (File.Exists(Archivo))
            foreach (string l in File.ReadAllLines(Archivo)) if (l.StartsWith(clave, StringComparison.OrdinalIgnoreCase)) return;
        object v = Leer(h, ruta, nombre);
        string t = "nada", d = "";
        if (v is int) { t = "dword"; d = ((int)v).ToString(); }
        else if (v is byte[]) { t = "bin"; d = Convert.ToBase64String((byte[])v); }
        else if (v is string[]) { t = "multi"; d = B64(string.Join("\n", (string[])v)); }
        else if (v is string) { t = "sz"; d = B64((string)v); }
        else if (v != null) throw new InvalidOperationException("Tipo de valor no esperado en " + ruta);
        File.AppendAllText(Archivo, clave + t + "|" + d + Environment.NewLine);
    }
    public static void Poner(string h, string ruta, string nombre, object valor, RegistryValueKind tipo)
    {
        Respaldar(h, ruta, nombre);
        using (RegistryKey k = Raiz(h).CreateSubKey(ruta)) k.SetValue(nombre, valor, tipo);
    }
    public static void Quitar(string h, string ruta, string nombre)
    {
        Respaldar(h, ruta, nombre);
        using (RegistryKey k = Raiz(h).OpenSubKey(ruta, true)) if (k != null) k.DeleteValue(nombre, false);
    }
    public static int Restaurar(List<string> errores)
    {
        if (!File.Exists(Archivo)) return 0;
        int n = 0;
        List<string> quedan = new List<string>();
        foreach (string l in File.ReadAllLines(Archivo))
        {
            string[] p = l.Split('|');
            if (p.Length != 5) continue;
            try
            {
                using (RegistryKey k = Raiz(p[0]).CreateSubKey(p[1]))
                {
                    if (p[3] == "nada") k.DeleteValue(p[2], false);
                    else if (p[3] == "dword") k.SetValue(p[2], int.Parse(p[4]), RegistryValueKind.DWord);
                    else if (p[3] == "bin") k.SetValue(p[2], Convert.FromBase64String(p[4]), RegistryValueKind.Binary);
                    else if (p[3] == "multi") k.SetValue(p[2], UnB64(p[4]).Split('\n'), RegistryValueKind.MultiString);
                    else if (p[3] == "sz") k.SetValue(p[2], UnB64(p[4]), RegistryValueKind.String);
                }
                n++;
            }
            catch (Exception e) { quedan.Add(l); errores.Add(p[1] + ": " + e.Message); }
        }
        if (quedan.Count == 0) File.Delete(Archivo); else File.WriteAllLines(Archivo, quedan.ToArray());
        return n;
    }
}

// Mapa de teclas de Windows ("Scancode Map"): funciona sin programa residente
static class Mapa
{
    public const string Ruta = @"SYSTEM\CurrentControlSet\Control\Keyboard Layout";
    public const string Nombre = "Scancode Map";

    // clave = tecla física, valor = lo que hará (0 = nada)
    public static Dictionary<int, int> Decodificar(byte[] b)
    {
        Dictionary<int, int> m = new Dictionary<int, int>();
        if (b == null || b.Length < 16) return m;
        int n = BitConverter.ToInt32(b, 8);
        for (int i = 0; i < n - 1 && 12 + i * 4 + 4 <= b.Length; i++)
            m[BitConverter.ToUInt16(b, 14 + i * 4)] = BitConverter.ToUInt16(b, 12 + i * 4);
        return m;
    }
    public static byte[] Codificar(Dictionary<int, int> m)
    {
        byte[] b = new byte[16 + m.Count * 4];
        BitConverter.GetBytes(m.Count + 1).CopyTo(b, 8);
        int i = 12;
        foreach (KeyValuePair<int, int> p in m)
        {
            BitConverter.GetBytes((ushort)p.Value).CopyTo(b, i);
            BitConverter.GetBytes((ushort)p.Key).CopyTo(b, i + 2);
            i += 4;
        }
        return b;
    }
    public static Dictionary<int, int> Leer() { return Decodificar(Reg.Leer("HKLM", Ruta, Nombre) as byte[]); }
    public static void Agregar(int fisica, int hace)
    {
        Dictionary<int, int> m = Leer();
        m[fisica] = hace;
        Reg.Poner("HKLM", Ruta, Nombre, Codificar(m), RegistryValueKind.Binary);
    }
}

#if FILTRO
// ===================================================================
//  FILTRO RESIDENTE (icono junto al reloj)
// ===================================================================
class Filtro : ApplicationContext
{
    AntiRebote anti = new AntiRebote();
    NotifyIcon icono = new NotifyIcon();
    System.Windows.Forms.Timer reloj = new System.Windows.Forms.Timer();
    Win.HookProc proc;
    IntPtr hook = IntPtr.Zero;
    bool pausa; DateTime cfgFecha; int tic;

    [STAThread]
    static void Main()
    {
        bool nuevo;
        using (Mutex m = new Mutex(true, "DoctorTeclado_Filtro", out nuevo))
        {
            if (!nuevo) return;
            Application.Run(new Filtro());
        }
    }
    Filtro()
    {
        proc = Gancho;
        Bitmap b = new Bitmap(16, 16);
        using (Graphics g = Graphics.FromImage(b))
        {
            g.Clear(Color.DarkGreen);
            g.DrawRectangle(Pens.White, 1, 4, 13, 8);
            g.DrawLine(Pens.White, 4, 10, 11, 10);
            g.DrawLine(Pens.White, 3, 7, 12, 7);
        }
        icono.Icon = Icon.FromHandle(b.GetHicon());
        icono.Visible = true;
        ContextMenuStrip menu = new ContextMenuStrip();
        menu.Items.Add("Pausar / reanudar", null, delegate { pausa = !pausa; Texto(); });
        menu.Items.Add("Filtrar más (+10 ms)", null, delegate { Cambiar(10); });
        menu.Items.Add("Filtrar menos (-10 ms)", null, delegate { Cambiar(-10); });
        menu.Items.Add("Ver teclas con rebote", null, delegate { Ver(); });
        menu.Items.Add("Cerrar filtro", null, delegate { Salir(); });
        icono.ContextMenuStrip = menu;
        Recargar(); Enganchar();
        reloj.Interval = 1500;
        reloj.Tick += delegate
        {
            Recargar();
            // Windows 7 puede soltar el gancho sin avisar si la PC se traba: se renueva cada 30 s
            if (++tic % 20 == 0 && !PruebaAbierta()) Enganchar();
        };
        reloj.Start();
    }
    static bool PruebaAbierta()
    {
        try { Mutex.OpenExisting("DoctorTeclado_Prueba").Close(); return true; }
        catch (WaitHandleCannotBeOpenedException) { return false; }
        catch (UnauthorizedAccessException) { return true; }
    }
    void Enganchar()
    {
        IntPtr nuevo = Win.SetWindowsHookEx(13, proc, Win.GetModuleHandle(null), 0);
        if (nuevo == IntPtr.Zero) return;
        if (hook != IntPtr.Zero) Win.UnhookWindowsHookEx(hook);
        hook = nuevo;
    }
    void Recargar()
    {
        try
        {
            DateTime f = File.Exists(Datos.Cfg) ? File.GetLastWriteTimeUtc(Datos.Cfg) : DateTime.MinValue;
            if (f == cfgFecha && tic > 0) return;
            Datos.LeerCfg(anti); cfgFecha = f;
            Texto();
        }
        catch (IOException) { }
    }
    void Texto() { icono.Text = "Filtro de teclado: " + (pausa ? "en pausa" : anti.Ms + " ms"); }
    void Cambiar(int d)
    {
        anti.Ms = Math.Max(5, Math.Min(150, anti.Ms + d));
        Datos.GuardarCfg(anti); Texto();
    }
    void Ver()
    {
        StringBuilder s = new StringBuilder();
        foreach (KeyValuePair<int, int> p in anti.Cuenta) s.AppendLine(Teclas.Nombre(p.Key) + ": " + p.Value + " rebotes frenados");
        if (s.Length == 0) s.Append("Todavía no se ha frenado ningún rebote.");
        MessageBox.Show(s.ToString(), "Filtro de teclado");
    }
    void Salir()
    {
        reloj.Stop();
        if (hook != IntPtr.Zero) Win.UnhookWindowsHookEx(hook);
        icono.Visible = false;
        ExitThread();
    }
    IntPtr Gancho(int code, IntPtr w, IntPtr l)
    {
        if (code == 0 && !pausa)
        {
            Win.KBDLL k = (Win.KBDLL)Marshal.PtrToStructure(l, typeof(Win.KBDLL));
            if ((k.flags & 0x10) == 0)   // lo inyectado (teclado en pantalla) no se toca
            {
                int id = Teclas.Normalizar(k.vk, k.scan, k.flags);
                if (id >= 0 && anti.Tragar(id, (k.flags & 0x80) == 0, k.time)) return (IntPtr)1;
            }
        }
        return Win.CallNextHookEx(hook, code, w, l);
    }
}
#else

// ===================================================================
//  INTERFAZ ASCII (teclado y mouse)
// ===================================================================
class Evento { public bool Mouse, Clic; public int X, Y, Rueda; public ConsoleKey Tecla; public char Ch; }

static class UI
{
    public const int W = 98, H = 32;
    static char[,] c = new char[H, W], pc = new char[H, W];
    static ConsoleColor[,] f = new ConsoleColor[H, W], b = new ConsoleColor[H, W], pf = new ConsoleColor[H, W], pb = new ConsoleColor[H, W];
    static IntPtr hin;
    static bool apretado;
    public const ConsoleColor Gris = ConsoleColor.Gray, Verde = ConsoleColor.Green, Amar = ConsoleColor.Yellow,
        Rojo = ConsoleColor.Red, Cian = ConsoleColor.Cyan, Blanco = ConsoleColor.White, Osc = ConsoleColor.DarkGray, Negro = ConsoleColor.Black;

    public static void Iniciar()
    {
        try
        {
            Console.Title = "Doctor Teclado";
            if (Win.Es)
            {
                Console.SetWindowSize(1, 1);
                Console.SetBufferSize(W, H);
                Console.SetWindowSize(Math.Min(W, Console.LargestWindowWidth), Math.Min(H, Console.LargestWindowHeight));
            }
        }
        catch (Exception) { }
        if (Win.Es)
        {
            hin = Win.GetStdHandle(-10);
            uint m;
            if (Win.GetConsoleMode(hin, out m)) Win.SetConsoleMode(hin, 0x80 | 0x10 | 0x08); // mouse sí, edición rápida no
        }
        try { Console.CursorVisible = false; } catch (Exception) { }
        Invalidar();
    }
    public static void Invalidar()
    {
        Console.ResetColor(); Console.Clear();
        for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) pc[y, x] = '\0';
    }
    public static void Limpiar() { for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { c[y, x] = ' '; f[y, x] = Gris; b[y, x] = Negro; } }
    public static void T(int x, int y, string s, ConsoleColor col) { T(x, y, s, col, Negro); }
    public static void T(int x, int y, string s, ConsoleColor col, ConsoleColor fondo)
    {
        if (y < 0 || y >= H) return;
        foreach (char ch in s)
        {
            if (x >= 0 && x < W) { c[y, x] = ch; f[y, x] = col; b[y, x] = fondo; }
            x++;
        }
    }
    public static void Caja(int x, int y, int w, int h, ConsoleColor col)
    {
        string raya = "+" + new string('-', w - 2) + "+";
        T(x, y, raya, col); T(x, y + h - 1, raya, col);
        for (int i = 1; i < h - 1; i++) { T(x, y + i, "|", col); T(x + w - 1, y + i, "|", col); }
    }
    public static void Pintar()
    {
        StringBuilder s = new StringBuilder();
        for (int y = 0; y < H; y++)
        {
            int x = 0;
            while (x < W)
            {
                if ((y == H - 1 && x == W - 1) || (c[y, x] == pc[y, x] && f[y, x] == pf[y, x] && b[y, x] == pb[y, x])) { x++; continue; }
                int ini = x; s.Length = 0;
                ConsoleColor a = f[y, x], z = b[y, x];
                while (x < W && f[y, x] == a && b[y, x] == z && !(y == H - 1 && x == W - 1))
                { s.Append(c[y, x]); pc[y, x] = c[y, x]; pf[y, x] = a; pb[y, x] = z; x++; }
                try { Console.SetCursorPosition(ini, y); } catch (ArgumentOutOfRangeException) { continue; }
                Console.ForegroundColor = a; Console.BackgroundColor = z;
                Console.Write(s.ToString());
            }
        }
    }
    public static void Marco(string titulo, string pie)
    {
        Limpiar();
        Caja(0, 0, W, H, ConsoleColor.DarkCyan);
        T(2, 1, "[=] DOCTOR TECLADO", Cian);
        T(W - 2 - titulo.Length, 1, titulo, Blanco);
        T(0, 2, "+" + new string('=', W - 2) + "+", ConsoleColor.DarkCyan);
        T(0, H - 3, "+" + new string('-', W - 2) + "+", ConsoleColor.DarkCyan);
        T(2, H - 2, pie, Osc);
    }
    public static List<string> Partir(string s, int ancho)
    {
        List<string> r = new List<string>();
        foreach (string par in s.Split('\n'))
        {
            if (par.Length <= ancho) { r.Add(par); continue; }
            string l = "";
            foreach (string p0 in par.Split(' '))
            {
                string p = p0;
                if (l.Length > 0 && l.Length + 1 + p.Length > ancho) { r.Add(l); l = ""; }
                while (p.Length > ancho) { r.Add(p.Substring(0, ancho)); p = p.Substring(ancho); }
                l = l.Length == 0 ? p : l + " " + p;
            }
            r.Add(l);
        }
        return r;
    }
    // Espera hasta ms milisegundos (-1 = siempre). null = nada pasó
    public static Evento Leer(int ms)
    {
        Stopwatch sw = Stopwatch.StartNew();
        while (true)
        {
            if (Win.Es)
            {
                uint n;
                while (Win.GetNumberOfConsoleInputEvents(hin, out n) && n > 0)
                {
                    Win.INPUT_RECORD r; uint l;
                    if (!Win.ReadConsoleInput(hin, out r, 1, out l) || l == 0) break;
                    if (r.type == 1 && r.keyDown != 0)
                    {
                        Evento e = new Evento(); e.Tecla = (ConsoleKey)r.vk; e.Ch = (char)r.ch; return e;
                    }
                    if (r.type == 2)
                    {
                        Evento e = new Evento(); e.Mouse = true; e.X = r.mx; e.Y = r.my;
                        if (r.mflags == 4) { e.Rueda = (int)r.buttons > 0 ? -1 : 1; return e; }
                        bool ahora = (r.buttons & 1) != 0;
                        e.Clic = ahora && !apretado; apretado = ahora;
                        return e;
                    }
                }
            }
            else if (Console.KeyAvailable)
            {
                ConsoleKeyInfo k = Console.ReadKey(true);
                Evento e = new Evento(); e.Tecla = k.Key; e.Ch = k.KeyChar; return e;
            }
            if (ms >= 0 && sw.ElapsedMilliseconds >= ms) return null;
            Thread.Sleep(15);
        }
    }
    public static void Vaciar() { if (Win.Es) Win.FlushConsoleInputBuffer(hin); apretado = false; }

    const string Atajos = "123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";
    // Devuelve el índice elegido o -1 (volver)
    public static int Menu(string titulo, string intro, string[] ops, string[] ayuda, string volver)
    {
        int sel = 0;
        List<string> top = intro == "" ? new List<string>() : Partir(intro, W - 8);
        int y0 = 4 + top.Count + (top.Count > 0 ? 1 : 0);
        int total = ops.Length + 1;
        while (true)
        {
            Marco(titulo, "Mouse: clic  |  Flechas + Enter  |  o el número/letra  |  Esc: " + volver.ToLower());
            for (int i = 0; i < top.Count; i++) T(4, 4 + i, top[i], Gris);
            for (int i = 0; i < total; i++)
            {
                bool fin = i == ops.Length;
                string s = " [" + (fin ? '0' : Atajos[i]) + "] " + (fin ? volver : ops[i]);
                T(4, y0 + i, s.PadRight(W - 8), i == sel ? Negro : (fin ? Osc : Blanco), i == sel ? Cian : Negro);
            }
            if (ayuda != null && sel < ayuda.Length)
            {
                List<string> a = Partir(ayuda[sel], W - 8);
                for (int i = 0; i < a.Count; i++) T(4, H - 3 - a.Count + i, a[i], Amar);
            }
            Pintar();
            Evento e = Leer(-1);
            if (e.Mouse)
            {
                int k = e.Y - y0;
                if (k >= 0 && k < total && e.X >= 4 && e.X < W - 4) { sel = k; if (e.Clic) return k == ops.Length ? -1 : k; }
                continue;
            }
            if (e.Tecla == ConsoleKey.UpArrow) sel = (sel + total - 1) % total;
            else if (e.Tecla == ConsoleKey.DownArrow || e.Tecla == ConsoleKey.Tab) sel = (sel + 1) % total;
            else if (e.Tecla == ConsoleKey.Enter) return sel == ops.Length ? -1 : sel;
            else if (e.Tecla == ConsoleKey.Escape || e.Ch == '0') return -1;
            else
            {
                int k = Atajos.IndexOf(char.ToUpperInvariant(e.Ch));
                if (e.Ch != '\0' && k >= 0 && k < ops.Length) return k;
            }
        }
    }
    public static bool Confirmar(string titulo, string texto, string si) { return Menu(titulo, texto, new string[] { si }, null, "Cancelar") == 0; }

    static ConsoleColor ColorDe(string l)
    {
        string t = l.TrimStart();
        if (t.StartsWith("[OK]")) return Verde;
        if (t.StartsWith("[!!]")) return Rojo;
        if (t.StartsWith("[! ]")) return Amar;
        if (t.StartsWith("==")) return Cian;
        return Gris;
    }
    public static void Pagina(string titulo, List<string> lineas)
    {
        List<string> l = new List<string>(); List<ConsoleColor> cs = new List<ConsoleColor>();
        foreach (string s in lineas)
        {
            int k = 0;
            foreach (string p in Partir(s, W - 13)) { l.Add((k++ > 0 && s.StartsWith("[") ? "     " : "") + p); cs.Add(ColorDe(s)); }
        }
        int alto = H - 7, pos = 0, max = Math.Max(0, l.Count - alto);
        while (true)
        {
            Marco(titulo, "");
            T(2, H - 2, "[ VOLVER ]", Negro, Cian);
            if (max > 0) { T(16, H - 2, "[ SUBIR ]", Negro, Gris); T(28, H - 2, "[ BAJAR ]", Negro, Gris); T(40, H - 2, (pos + 1) + "-" + Math.Min(l.Count, pos + alto) + " de " + l.Count, Osc); }
            for (int i = 0; i < alto && pos + i < l.Count; i++) T(3, 3 + i, l[pos + i], cs[pos + i]);
            Pintar();
            Evento e = Leer(-1);
            int d = 0;
            if (e.Mouse)
            {
                d = e.Rueda * 3;
                if (e.Clic && e.Y == H - 2) { if (e.X >= 2 && e.X < 12) return; if (e.X >= 16 && e.X < 25) d = -10; if (e.X >= 28 && e.X < 37) d = 10; }
            }
            else if (e.Tecla == ConsoleKey.UpArrow) d = -1;
            else if (e.Tecla == ConsoleKey.DownArrow) d = 1;
            else if (e.Tecla == ConsoleKey.PageUp) d = -alto;
            else if (e.Tecla == ConsoleKey.PageDown || e.Tecla == ConsoleKey.Spacebar) d = alto;
            else if (e.Tecla == ConsoleKey.Escape || e.Tecla == ConsoleKey.Enter || e.Ch == '0') return;
            pos = Math.Max(0, Math.Min(max, pos + d));
        }
    }
    public static void Espera(string texto)
    {
        Marco("Trabajando", "No cierres esta ventana");
        List<string> l = Partir(texto, 60);
        Caja(16, 11, 66, l.Count + 4, Amar);
        for (int i = 0; i < l.Count; i++) T(19, 13 + i, l[i], Blanco);
        Pintar();
    }
    public static void DibujarTeclado(int ox, int oy, Converter<Tecla, ConsoleColor> letra, Converter<Tecla, ConsoleColor> fondo)
    {
        foreach (Tecla t in Teclas.Todas)
        {
            int y = oy + t.Fila * 2 + (t.Fila > 0 ? 1 : 0);
            string r = "+" + new string('-', t.W - 1) + "+";
            T(ox + t.X, y, r, Osc); T(ox + t.X, y + 2, r, Osc);
            T(ox + t.X, y + 1, "|", Osc); T(ox + t.X + t.W, y + 1, "|", Osc);
            string s = t.Txt.Length > t.W - 1 ? t.Txt.Substring(0, t.W - 1) : t.Txt;
            int izq = (t.W - 1 - s.Length) / 2;
            T(ox + t.X + 1, y + 1, (new string(' ', izq) + s).PadRight(t.W - 1), letra(t), fondo(t));
        }
    }
    public static Tecla TeclaEn(int ox, int oy, int x, int y)
    {
        foreach (Tecla t in Teclas.Todas)
            if (y == oy + t.Fila * 2 + (t.Fila > 0 ? 1 : 0) + 1 && x > ox + t.X && x < ox + t.X + t.W) return t;
        return null;
    }
    public static int ElegirTecla(string titulo, string texto)
    {
        Tecla sel = Teclas.Todas[14];
        while (true)
        {
            Marco(titulo, "Clic en la tecla  |  o flechas + Enter  |  Esc: cancelar");
            List<string> l = Partir(texto, W - 6);
            for (int i = 0; i < l.Count; i++) T(3, 4 + i, l[i], Blanco);
            Tecla s = sel;
            DibujarTeclado(2, 9, delegate(Tecla t) { return t == s ? Negro : Blanco; }, delegate(Tecla t) { return t == s ? Cian : Negro; });
            T(3, 26, "Elegida: " + Teclas.Nombre(sel.Id), Amar);
            T(W - 16, 26, "[ CANCELAR ]", Negro, Gris);
            Pintar();
            Evento e = Leer(-1);
            if (e.Mouse)
            {
                Tecla t = TeclaEn(2, 9, e.X, e.Y);
                if (t != null) { sel = t; if (e.Clic) return t.Id; }
                else if (e.Clic && e.Y == 26 && e.X >= W - 16) return -1;
                continue;
            }
            if (e.Tecla == ConsoleKey.Escape) return -1;
            if (e.Tecla == ConsoleKey.Enter) return sel.Id;
            int dx = e.Tecla == ConsoleKey.LeftArrow ? -1 : e.Tecla == ConsoleKey.RightArrow ? 1 : 0;
            int dy = e.Tecla == ConsoleKey.UpArrow ? -1 : e.Tecla == ConsoleKey.DownArrow ? 1 : 0;
            Tecla mejor = null; int dist = int.MaxValue;
            foreach (Tecla t in Teclas.Todas)
            {
                int d = (2 * t.X + t.W) - (2 * sel.X + sel.W);
                if (dx != 0 && (t.Fila != sel.Fila || d * dx <= 0)) continue;
                if (dy != 0 && t.Fila != sel.Fila + dy) continue;
                if (dx == 0 && dy == 0) continue;
                if (Math.Abs(d) < dist) { dist = Math.Abs(d); mejor = t; }
            }
            if (mejor != null) sel = mejor;
        }
    }
}

// ===================================================================
//  PRUEBA EN VIVO
// ===================================================================
class Pulso { public int Id; public bool Baja; public uint T; }

class Prueba
{
    public const int Rebote = 45, Pegada = 8000;
    public Dictionary<int, int> Veces = new Dictionary<int, int>();
    public Dictionary<int, int> Dobles = new Dictionary<int, int>();
    public Dictionary<int, uint> Abajo = new Dictionary<int, uint>();
    public Dictionary<int, bool> Pegadas = new Dictionary<int, bool>();
    Dictionary<int, uint> soltada = new Dictionary<int, uint>();
    public int Ultima = -1;

    public void Recibir(Pulso p)
    {
        if (p.Baja)
        {
            if (Abajo.ContainsKey(p.Id)) return;    // repetición automática
            Abajo[p.Id] = p.T; Ultima = p.Id;
            int n; Veces.TryGetValue(p.Id, out n); Veces[p.Id] = n + 1;
            uint u;
            if (soltada.TryGetValue(p.Id, out u) && unchecked(p.T - u) < Rebote)
            { Dobles.TryGetValue(p.Id, out n); Dobles[p.Id] = n + 1; }
        }
        else { Abajo.Remove(p.Id); soltada[p.Id] = p.T; }
    }
    public void Revisar(uint ahora)
    {
        foreach (KeyValuePair<int, uint> p in Abajo)
            if (unchecked(ahora - p.Value) > Pegada && unchecked(ahora - p.Value) < 0x7FFFFFFF) Pegadas[p.Key] = true;
    }
    public static string Nombres(IEnumerable<int> ids)
    {
        List<string> n = new List<string>();
        foreach (int i in ids) n.Add(Teclas.Nombre(i));
        return string.Join(", ", n.ToArray());
    }
    public List<string> Resumen()
    {
        List<string> r = new List<string>();
        List<int> faltan = new List<int>();
        foreach (Tecla t in Teclas.Todas) if (!Veces.ContainsKey(t.Id)) faltan.Add(t.Id);
        r.Add("== Resultado de la prueba ==");
        r.Add("[OK] Teclas que sí llegaron a Windows: " + (Teclas.Todas.Count - faltan.Count) + " de " + Teclas.Todas.Count);
        if (Dobles.Count > 0) r.Add("[!!] Escriben doble: " + Nombres(Dobles.Keys) + ". Solución: menú principal > Filtro anti doble letra.");
        if (Pegadas.Count > 0) r.Add("[!!] Quedaron pegadas más de 8 segundos: " + Nombres(Pegadas.Keys) + ". Límpiala o bloquéala en 'Reasignar o bloquear tecla'.");
        if (Dobles.Count == 0 && Pegadas.Count == 0) r.Add("[OK] Ninguna tecla escribió doble ni se quedó pegada.");
        if (faltan.Count > 0)
        {
            r.Add("[! ] No se recibieron (no las presionaste, no existen en tu teclado o están muertas): " + Nombres(faltan));
            r.Add("");
            r.Add("Si presionaste una y no llegó, casi siempre es falla física de esa tecla. Puedes limpiarla o pasar su función a otra en 'Reasignar o bloquear tecla'. La tecla Fn no la ve Windows: es normal.");
        }
        return r;
    }

    // --- captura ---
    Queue<Pulso> cola = new Queue<Pulso>();
    Win.HookProc proc; IntPtr hook, ventana; uint hilo; bool falla;
    ManualResetEvent listo = new ManualResetEvent(false);

    IntPtr Gancho(int code, IntPtr w, IntPtr l)
    {
        if (code == 0)
        {
            Win.KBDLL k = (Win.KBDLL)Marshal.PtrToStructure(l, typeof(Win.KBDLL));
            if (Win.GetForegroundWindow() == ventana && (k.flags & 0x10) == 0)
            {
                Pulso p = new Pulso(); p.Id = Teclas.Normalizar(k.vk, k.scan, k.flags); p.Baja = (k.flags & 0x80) == 0; p.T = k.time;
                if (p.Id >= 0) lock (cola) cola.Enqueue(p);
                return (IntPtr)1;
            }
        }
        return Win.CallNextHookEx(hook, code, w, l);
    }
    void Bucle()
    {
        hilo = Win.GetCurrentThreadId();
        hook = Win.SetWindowsHookEx(13, proc, Win.GetModuleHandle(null), 0);
        falla = hook == IntPtr.Zero;
        listo.Set();
        if (falla) return;
        Win.MSG m;
        while (Win.GetMessage(out m, IntPtr.Zero, 0, 0) > 0) { }
        Win.UnhookWindowsHookEx(hook);
    }
    public static List<string> Correr()
    {
        Prueba p = new Prueba();
        Mutex marca = null;
        if (Win.Es)
        {
            marca = new Mutex(false, "DoctorTeclado_Prueba");
            p.ventana = Win.GetForegroundWindow(); p.proc = p.Gancho;
            Thread h = new Thread(p.Bucle); h.IsBackground = true; h.Start(); p.listo.WaitOne();
            if (p.falla) { marca.Close(); return new List<string>(new string[] { "[!!] Windows no dejó iniciar la prueba en vivo. Reinicia la PC y vuelve a intentar." }); }
        }
        DateTime actividad = DateTime.Now; int esc = 0;
        try
        {
            while (true)
            {
                List<Pulso> nuevos = new List<Pulso>();
                lock (p.cola) while (p.cola.Count > 0) nuevos.Add(p.cola.Dequeue());
                foreach (Pulso u in nuevos)
                {
                    bool nueva = u.Baja && !p.Abajo.ContainsKey(u.Id);
                    p.Recibir(u);
                    if (nueva) { actividad = DateTime.Now; esc = u.Id == 1 ? esc + 1 : 0; }
                }
                p.Revisar(unchecked((uint)Environment.TickCount));
                int resta = 90 - (int)(DateTime.Now - actividad).TotalSeconds;
                if (esc >= 3 || resta <= 0) break;

                UI.Marco("Prueba en vivo", "");
                UI.T(3, 4, "Presiona TODAS las teclas, una por una. Mientras pruebas no escriben nada en Windows.", UI.Blanco);
                UI.T(3, 5, "Para terminar: clic en [ TERMINAR ], Esc 3 veces seguidas, o espera " + resta + " s sin tocar nada.", UI.Gris);
                UI.DibujarTeclado(2, 8,
                    delegate(Tecla t) { return p.Veces.ContainsKey(t.Id) || p.Abajo.ContainsKey(t.Id) ? UI.Negro : UI.Gris; },
                    delegate(Tecla t)
                    {
                        if (p.Pegadas.ContainsKey(t.Id) || p.Dobles.ContainsKey(t.Id)) return UI.Rojo;
                        if (p.Abajo.ContainsKey(t.Id)) return UI.Amar;
                        return p.Veces.ContainsKey(t.Id) ? UI.Verde : UI.Negro;
                    });
                UI.T(3, 24, " verde ", UI.Negro, UI.Verde); UI.T(11, 24, "funciona", UI.Gris);
                UI.T(22, 24, " amarillo ", UI.Negro, UI.Amar); UI.T(33, 24, "apretada", UI.Gris);
                UI.T(44, 24, " rojo ", UI.Negro, UI.Rojo); UI.T(51, 24, "escribe doble o está pegada", UI.Gris);
                if (p.Ultima >= 0) UI.T(3, 26, "Última: " + Teclas.Nombre(p.Ultima), UI.Amar);
                UI.T(2, UI.H - 2, "[ TERMINAR ]", UI.Negro, UI.Cian);
                UI.Pintar();
                Evento e = UI.Leer(40);
                if (e != null && e.Clic && e.Y == UI.H - 2 && e.X < 15) break;
                if (e != null && !e.Mouse && !Win.Es) break;
            }
        }
        finally
        {
            if (Win.Es) { Win.PostThreadMessage(p.hilo, 0x12, IntPtr.Zero, IntPtr.Zero); marca.Close(); UI.Vaciar(); }
        }
        return p.Resumen();
    }
}

// ===================================================================
//  DIAGNOSTICO
// ===================================================================
class Hallazgo { public int Nivel; public string Txt; public string Fix; public Hallazgo(int n, string t, string f) { Nivel = n; Txt = t; Fix = f; } }
class Disp { public string Nombre, Id; public int Error; }

static class Diag
{
    public const string ClaseTeclado = "{4d36e96b-e325-11ce-bfc1-08002be10318}";
    public const string RutaClase = @"SYSTEM\CurrentControlSet\Control\Class\" + ClaseTeclado;
    public const string RutaServ = @"SYSTEM\CurrentControlSet\Services\";
    public static readonly string[] Servicios = { "kbdclass", "kbdhid", "i8042prt", "HidUsb" };

    public static List<Disp> Dispositivos(string donde)
    {
        List<Disp> r = new List<Disp>();
        using (ManagementObjectSearcher s = new ManagementObjectSearcher("SELECT Name, PNPDeviceID, ConfigManagerErrorCode FROM Win32_PnPEntity WHERE " + donde))
            foreach (ManagementObject o in s.Get())
            {
                Disp d = new Disp();
                d.Nombre = Convert.ToString(o["Name"]); d.Id = Convert.ToString(o["PNPDeviceID"]);
                d.Error = o["ConfigManagerErrorCode"] == null ? 0 : Convert.ToInt32(o["ConfigManagerErrorCode"]);
                r.Add(d);
            }
        return r;
    }
    public static string TextoError(int c)
    {
        switch (c)
        {
            case 1: return "mal configurado";
            case 3: return "controlador dañado o falta memoria";
            case 10: return "no puede iniciar";
            case 14: return "falta reiniciar la PC";
            case 18: return "hay que reinstalar el controlador";
            case 19: return "su registro está dañado";
            case 22: return "está deshabilitado";
            case 24: return "no está presente o está fallando";
            case 28: return "no tiene controlador instalado";
            case 31: return "Windows no puede cargar su controlador";
            case 32: return "el servicio del controlador está deshabilitado";
            case 37: return "el controlador no pudo iniciar";
            case 39: return "el controlador está dañado o falta";
            case 43: return "el aparato reportó una falla";
            case 45: return "no está conectado";
            case 52: return "el controlador no tiene firma válida";
            default: return "problema código " + c;
        }
    }
    static string Conexion(string id)
    {
        string u = id.ToUpperInvariant();
        if (u.StartsWith("ACPI")) return "integrado o PS/2";
        if (u.IndexOf("00001124") >= 0 || u.StartsWith("BTH")) return "Bluetooth";
        if (u.StartsWith("USB") || u.StartsWith("HID")) return "USB";
        return "otro";
    }
    static bool Bandera(string ruta)
    {
        int v;
        return int.TryParse(Convert.ToString(Reg.Leer("HKCU", ruta, "Flags")), out v) && (v & 1) != 0;
    }
    public static List<Hallazgo> Correr()
    {
        List<Hallazgo> h = new List<Hallazgo>();
        try
        {
            List<Disp> t = Dispositivos("ClassGuid='" + ClaseTeclado + "'");
            if (t.Count == 0) h.Add(new Hallazgo(2, "Windows no ve NINGUN teclado. Revisa cable o puerto; si es USB, prueba un puerto negro (USB 2.0).", "rescan"));
            foreach (Disp d in t)
                if (d.Error == 0) h.Add(new Hallazgo(0, "Teclado detectado: " + d.Nombre + " (" + Conexion(d.Id) + ")", null));
                else h.Add(new Hallazgo(2, "Teclado con problema: " + d.Nombre + ": " + TextoError(d.Error) + " (código " + d.Error + ")", d.Error == 14 ? null : d.Error == 32 ? "servicios" : "reinstalar"));
            foreach (Disp d in Dispositivos("ConfigManagerErrorCode<>0"))
            {
                string u = (d.Nombre + d.Id).ToUpperInvariant();
                bool usb3 = u.IndexOf("USB3") >= 0 || u.IndexOf("XHCI") >= 0 || u.IndexOf("USB 3") >= 0 || (d.Error == 28 && (u.IndexOf("BUS SERIE") >= 0 || u.IndexOf("SERIAL BUS") >= 0));
                if (usb3) h.Add(new Hallazgo(2, "Los puertos USB 3.0 (azules) no tienen controlador: " + d.Nombre + ". Windows 7 no lo trae. Conecta el teclado en un puerto negro y baja el controlador USB 3.0 de la página del fabricante de tu PC.", null));
                else if (u.StartsWith("USB") || u.IndexOf(@"USB\") >= 0 || u.IndexOf(@"HID\") >= 0)
                    h.Add(new Hallazgo(1, "Aparato USB con problema: " + d.Nombre + ": " + TextoError(d.Error), "rescan"));
            }
        }
        catch (Exception e) { h.Add(new Hallazgo(1, "No pude leer la lista de aparatos: " + e.Message, null)); }

        string[] fil = Reg.Lista("HKLM", RutaClase, "UpperFilters");
        List<string> extra = new List<string>(); bool kbd = false;
        foreach (string x in fil) if (string.Equals(x, "kbdclass", StringComparison.OrdinalIgnoreCase)) kbd = true; else if (x.Trim() != "") extra.Add(x);
        if (!kbd) h.Add(new Hallazgo(2, "Falta 'kbdclass' en el registro: sin eso ningún teclado funciona.", "filtros"));
        foreach (string x in extra)
        {
            bool existe = Reg.Leer("HKLM", RutaServ + x, "Start") != null;
            h.Add(existe ? new Hallazgo(1, "Un programa metió un filtro en el teclado: '" + x + "'. Puede ser normal (software del teclado, máquinas virtuales). Quítalo solo si el teclado falla.", null)
                         : new Hallazgo(2, "Quedó el filtro '" + x + "' de un programa ya desinstalado: eso apaga el teclado.", "filtros"));
        }
        if (kbd && extra.Count == 0) h.Add(new Hallazgo(0, "Los filtros del controlador están limpios.", null));

        bool serv = true;
        foreach (string s in Servicios)
        {
            object v = Reg.Leer("HKLM", RutaServ + s, "Start");
            if (v is int && (int)v == 4) { serv = false; h.Add(new Hallazgo(2, "El servicio del controlador '" + s + "' está deshabilitado.", "servicios")); }
        }
        if (serv) h.Add(new Hallazgo(0, "Los servicios del teclado están activos.", null));

        if (Win.Es)
        {
            string falta = "";
            foreach (string a in new string[] { "kbdclass.sys", "kbdhid.sys", "i8042prt.sys", "hidusb.sys", "hidclass.sys" })
                if (!File.Exists(Path.Combine(Environment.SystemDirectory, "drivers\\" + a))) falta += " " + a;
            h.Add(falta == "" ? new Hallazgo(0, "Están todos los archivos del controlador.", null)
                              : new Hallazgo(1, "No encuentro estos archivos del controlador:" + falta, "sfc"));
        }

        bool acc = false;
        if (Bandera(@"Control Panel\Accessibility\Keyboard Response")) { acc = true; h.Add(new Hallazgo(2, "Teclas filtro ACTIVADAS: hay que dejar apretada la tecla para que escriba.", "accesibilidad")); }
        if (Bandera(@"Control Panel\Accessibility\StickyKeys")) { acc = true; h.Add(new Hallazgo(1, "Teclas especiales activadas: Shift, Ctrl o Alt pueden quedarse 'pegadas'.", "accesibilidad")); }
        if (Bandera(@"Control Panel\Accessibility\ToggleKeys")) { acc = true; h.Add(new Hallazgo(1, "Teclas de alternancia activadas: suena un pitido con Mayús o Num.", "accesibilidad")); }
        if (!acc) h.Add(new Hallazgo(0, "Teclas filtro y teclas especiales están apagadas.", null));

        Dictionary<int, int> m = Mapa.Leer();
        if (m.Count == 0) h.Add(new Hallazgo(0, "No hay teclas reasignadas.", null));
        foreach (KeyValuePair<int, int> p in m)
            h.Add(new Hallazgo(1, "Tecla reasignada: " + Teclas.Nombre(p.Key) + (p.Value == 0 ? " no hace nada" : " funciona como " + Teclas.Nombre(p.Value)) + ". Si no lo hiciste tú, quítalo.", null));

        string vel = Convert.ToString(Reg.Leer("HKCU", @"Control Panel\Keyboard", "KeyboardDelay"));
        if (vel == "3") h.Add(new Hallazgo(1, "La repetición de teclas está en lo más lento.", "velocidad"));

        List<string> idi = Idioma.Actuales();
        if (idi.Count > 0) h.Add(new Hallazgo(idi.Count > 1 ? 1 : 0, "Distribución del teclado: " + string.Join(", ", idi.ToArray()) + (idi.Count > 1 ? ". Tienes varias: con Alt+Shift se cambian sin querer y salen otros símbolos." : ""), null));

        if (Win.Es)
        {
            if ((Win.GetKeyState(0x14) & 1) != 0) h.Add(new Hallazgo(1, "Bloq Mayús está encendido.", null));
            string peg = "";
            foreach (int vk in new int[] { 0x10, 0x11, 0x12, 0x5B, 0x5C }) if ((Win.GetAsyncKeyState(vk) & 0x8000) != 0) peg += (vk == 0x10 ? " Shift" : vk == 0x11 ? " Ctrl" : vk == 0x12 ? " Alt" : " Windows");
            if (peg != "") h.Add(new Hallazgo(2, "Windows cree que está apretada:" + peg, "soltar"));
            foreach (Process p in Process.GetProcesses())
            {
                string n = p.ProcessName.ToLowerInvariant();
                if (n.StartsWith("autohotkey") || n == "keytweak" || n == "sharpkeys" || n == "keyremapper" || n == "inputmapper")
                    h.Add(new Hallazgo(1, "Está abierto " + p.ProcessName + ", que puede cambiar tus teclas. Ciérralo y prueba.", null));
            }
        }
        return h;
    }
    public static List<string> Lineas(List<Hallazgo> h)
    {
        List<string> r = new List<string>();
        for (int n = 2; n >= 0; n--)
            foreach (Hallazgo x in h) if (x.Nivel == n)
                {
                    Fix f = x.Fix == null ? null : Fix.Buscar(x.Fix);
                    r.Add((n == 2 ? "[!!] " : n == 1 ? "[! ] " : "[OK] ") + x.Txt + (f == null ? "" : "\n--> Solución: " + f.Nombre));
                }
        return r;
    }
}

static class Idioma
{
    public static readonly string[] Codigo = { "0000080a", "0000040a", "00000409", "00020409" };
    public static readonly string[] Nombre = { "Español latinoamericano (Ñ, @ con AltGr+Q)", "Español de España (Ñ, @ con AltGr+2)", "Inglés de Estados Unidos (sin Ñ, @ con Shift+2)", "Inglés internacional (acentos con ')" };
    const string Pre = @"Keyboard Layout\Preload", Sub = @"Keyboard Layout\Substitutes";

    static List<string> Preload()
    {
        List<string> r = new List<string>();
        for (int i = 1; i < 30; i++) { string v = Reg.Leer("HKCU", Pre, i.ToString()) as string; if (v == null) break; r.Add(v.ToLowerInvariant()); }
        return r;
    }
    public static List<string> Actuales()
    {
        List<string> r = new List<string>();
        foreach (string v in Preload())
        {
            string real = (Reg.Leer("HKCU", Sub, v) as string ?? v).ToLowerInvariant();
            int k = Array.IndexOf(Codigo, real);
            string n = k >= 0 ? Nombre[k].Substring(0, Nombre[k].IndexOf(" (")) : Reg.Leer("HKLM", @"SYSTEM\CurrentControlSet\Control\Keyboard Layouts\" + real, "Layout Text") as string;
            r.Add(n ?? real);
        }
        return r;
    }
    public static void Poner(int i)
    {
        string real = Codigo[i], lang = "0000" + real.Substring(4);
        List<string> l = Preload();
        l.Remove(lang); l.Insert(0, lang);
        for (int k = 0; k < l.Count; k++) Reg.Poner("HKCU", Pre, (k + 1).ToString(), l[k], RegistryValueKind.String);
        if (real != lang) Reg.Poner("HKCU", Sub, lang, real, RegistryValueKind.String);
        else if (Reg.Leer("HKCU", Sub, lang) != null) Reg.Quitar("HKCU", Sub, lang);
        if (!Win.Es) return;
        IntPtr hkl = Win.LoadKeyboardLayout(real, 1 | 2 | 8);
        if (hkl == IntPtr.Zero) throw new InvalidOperationException("Quedó guardado, pero hay que cerrar sesión para que se aplique.");
        Win.SpiPtr(0x5A, 0, ref hkl, 3);
        Win.PostMessage((IntPtr)0xFFFF, 0x50, IntPtr.Zero, hkl);
    }
}

// ===================================================================
//  SOLUCIONES
// ===================================================================
delegate void Accion(List<string> log);
class Fix
{
    public string Id, Nombre, Ayuda; public bool Admin, Auto; public Accion Hacer;
    public Fix(string id, string n, string a, bool admin, bool auto, Accion h) { Id = id; Nombre = n; Ayuda = a; Admin = admin; Auto = auto; Hacer = h; }

    public static readonly Fix[] Todos = {
        new Fix("soltar", "Soltar teclas pegadas", "Le avisa a Windows que Shift, Ctrl, Alt y Windows ya no están apretadas. Instantáneo.", false, true, Arreglos.Soltar),
        new Fix("accesibilidad", "Apagar teclas filtro y especiales", "Para cuando hay que dejar apretada la tecla o Shift se queda pegado. También apaga el atajo de 5 veces Shift.", false, true, Arreglos.Accesibilidad),
        new Fix("velocidad", "Velocidad de escritura normal", "Regresa la espera y la repetición de teclas a un valor rápido.", false, true, Arreglos.Velocidad),
        new Fix("idioma", "Corregir idioma (Ñ, @ y acentos)", "Para cuando salen símbolos que no son. Eliges la distribución de tu teclado.", false, false, Arreglos.IdiomaMenu),
        new Fix("num", "Prender o apagar Bloq Num", "Para laptops que escriben números en vez de letras, o cuando el teclado numérico no escribe.", false, false, Arreglos.Num),
        new Fix("rescan", "Buscar el teclado otra vez", "Lo mismo que 'Buscar cambios de hardware' en el Administrador de dispositivos.", true, true, Arreglos.Rescan),
        new Fix("energia", "Evitar que Windows apague el USB", "Para teclados USB que se desconectan solos o no despiertan.", true, false, Arreglos.Energia),
        new Fix("filtros", "Limpiar filtros del controlador", "Deja solo el filtro original de Windows. Arregla los códigos 19 y 39. Pide reiniciar. El software especial del teclado (macros) puede dejar de funcionar.", true, true, Arreglos.Filtros),
        new Fix("servicios", "Activar servicios del teclado", "Reactiva los controladores base si algo los deshabilitó. Pide reiniciar.", true, true, Arreglos.Servicios),
        new Fix("reinstalar", "Reinstalar el controlador", "Quita el teclado y deja que Windows lo instale de nuevo. El teclado se apaga unos segundos: usa el mouse. Puede pedir reiniciar.", true, true, Arreglos.Reinstalar),
        new Fix("generico", "Poner el controlador genérico de Microsoft", "Cambia el controlador de la marca por el estándar de Windows. Útil si falló tras instalar software del teclado.", true, false, Arreglos.Generico),
        new Fix("mapa", "Quitar todas las teclas reasignadas", "Borra el mapa de teclas de Windows. Pide reiniciar.", true, false, Arreglos.QuitarMapa),
        new Fix("sfc", "Reparar archivos de Windows (SFC)", "Revisa y repara archivos del sistema. Tarda de 10 a 30 minutos en otra ventana.", true, false, Arreglos.Sfc),
    };
    public static Fix Buscar(string id) { foreach (Fix f in Todos) if (f.Id == id) return f; return null; }

    public static List<string> Aplicar(List<Fix> l)
    {
        List<string> log = new List<string>();
        foreach (Fix f in l)
        {
            log.Add("== " + f.Nombre + " ==");
            if (f.Admin && !App.Admin) { log.Add("[!!] Necesita permiso de administrador. Cierra y abre el programa aceptando el permiso."); continue; }
            UI.Espera(f.Nombre + "...");
            try { f.Hacer(log); }
            catch (Exception e) { log.Add("[!!] No se pudo: " + e.Message); }
        }
        return log;
    }
}

static class Arreglos
{
    const string Acc = @"Control Panel\Accessibility\";

    static string ErrWin() { return new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error()).Message; }

    public static void Soltar(List<string> log)
    {
        if (Win.Es)
        {
            foreach (int vk in new int[] { 0xA0, 0xA2, 0xA4 }) Win.keybd_event((byte)vk, 0, 2, UIntPtr.Zero);
            foreach (int vk in new int[] { 0xA3, 0xA5, 0x5B, 0x5C }) Win.keybd_event((byte)vk, 0, 3, UIntPtr.Zero);
            Win.keybd_event(0xA1, 0x36, 2, UIntPtr.Zero);
        }
        log.Add("[OK] Teclas liberadas. Si vuelve a pasar enseguida, la tecla está atorada físicamente.");
    }
    static void Flag(string sub, int quitar, int defecto)
    {
        int v;
        if (!int.TryParse(Convert.ToString(Reg.Leer("HKCU", Acc + sub, "Flags")), out v)) v = defecto;
        Reg.Poner("HKCU", Acc + sub, "Flags", (v & ~quitar).ToString(), RegistryValueKind.String);
    }
    // Aplica en vivo lo que dice el registro (sirve al arreglar y al deshacer)
    public static void RefrescarVivo()
    {
        if (!Win.Es) return;
        int v;
        Win.ACC2 a = new Win.ACC2(); a.size = 8;
        if (int.TryParse(Convert.ToString(Reg.Leer("HKCU", Acc + "StickyKeys", "Flags")), out v)) { a.flags = (uint)v; Win.SpiAcc(0x3B, 8, ref a, 2); }
        if (int.TryParse(Convert.ToString(Reg.Leer("HKCU", Acc + "ToggleKeys", "Flags")), out v)) { a.flags = (uint)v; Win.SpiAcc(0x35, 8, ref a, 2); }
        Win.FILTERKEYS f = new Win.FILTERKEYS(); f.size = 24;
        if (int.TryParse(Convert.ToString(Reg.Leer("HKCU", Acc + "Keyboard Response", "Flags")), out v) && Win.SpiFilter(0x32, 24, ref f, 0)) { f.flags = (uint)v; Win.SpiFilter(0x33, 24, ref f, 2); }
        if (int.TryParse(Convert.ToString(Reg.Leer("HKCU", @"Control Panel\Keyboard", "KeyboardDelay")), out v)) Win.SpiInt(0x17, (uint)v, IntPtr.Zero, 2);
        if (int.TryParse(Convert.ToString(Reg.Leer("HKCU", @"Control Panel\Keyboard", "KeyboardSpeed")), out v)) Win.SpiInt(0x0B, (uint)v, IntPtr.Zero, 2);
    }
    public static void Accesibilidad(List<string> log)
    {
        Flag("StickyKeys", 1 | 4, 510); Flag("ToggleKeys", 1 | 4, 62); Flag("Keyboard Response", 1 | 4, 126);
        RefrescarVivo();
        log.Add("[OK] Teclas filtro, especiales y de alternancia apagadas.");
    }
    public static void Velocidad(List<string> log)
    {
        Reg.Poner("HKCU", @"Control Panel\Keyboard", "KeyboardDelay", "1", RegistryValueKind.String);
        Reg.Poner("HKCU", @"Control Panel\Keyboard", "KeyboardSpeed", "31", RegistryValueKind.String);
        RefrescarVivo();
        log.Add("[OK] Velocidad normal puesta.");
    }
    public static void IdiomaMenu(List<string> log)
    {
        int i = UI.Menu("Idioma del teclado", "¿Cuál es tu teclado? Mira la tecla del 2: si la @ está en la Q es latinoamericano; si está en el 2 junto con comillas, es de España; si no hay Ñ, es inglés.", Idioma.Nombre, null, "Cancelar");
        if (i < 0) { log.Add("Sin cambios."); return; }
        Idioma.Poner(i);
        log.Add("[OK] Quedó: " + Idioma.Nombre[i]);
        log.Add("Si algún programa abierto sigue igual, ciérralo y ábrelo.");
    }
    public static void Num(List<string> log)
    {
        if (Win.Es) { Win.keybd_event(0x90, 0x45, 1, UIntPtr.Zero); Win.keybd_event(0x90, 0x45, 3, UIntPtr.Zero); Thread.Sleep(80); }
        log.Add("[OK] Cambié Bloq Num. En laptops también se hace con Fn + la tecla NumLk (suele ser F11, Ins o Bloq Despl).");
    }
    static bool BuscarHw()
    {
        uint dn;
        return Win.CM_Locate_DevNodeW(out dn, null, 0) == 0 && Win.CM_Reenumerate_DevNode(dn, 0) == 0;
    }
    public static void Rescan(List<string> log)
    {
        if (!BuscarHw()) { log.Add("[!!] Windows no pudo buscar aparatos."); return; }
        Thread.Sleep(3000);
        log.Add("[OK] Búsqueda hecha. Haz otra vez el diagnóstico para ver si apareció.");
    }
    static int Correr(string exe, string args)
    {
        ProcessStartInfo i = new ProcessStartInfo(exe, args); i.UseShellExecute = false; i.CreateNoWindow = true;
        using (Process p = Process.Start(i)) { p.WaitForExit(); return p.ExitCode; }
    }
    public const string UsbPlan = "2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 ";
    public static void PonerEnergia(int v)
    {
        int r = Correr("powercfg.exe", "-setacvalueindex SCHEME_CURRENT " + UsbPlan + v);
        r |= Correr("powercfg.exe", "-setdcvalueindex SCHEME_CURRENT " + UsbPlan + v);
        r |= Correr("powercfg.exe", "-setactive SCHEME_CURRENT");
        if (r != 0) throw new InvalidOperationException("powercfg respondió con error " + r);
    }
    public static void Energia(List<string> log)
    {
        File.WriteAllText(Path.Combine(Datos.Dir, "energia.txt"), "1");
        PonerEnergia(0);
        log.Add("[OK] Windows ya no apagará los puertos USB para ahorrar energía (en el plan de energía actual).");
    }
    public static void Filtros(List<string> log)
    {
        string[] antes = Reg.Lista("HKLM", Diag.RutaClase, "UpperFilters");
        Reg.Poner("HKLM", Diag.RutaClase, "UpperFilters", new string[] { "kbdclass" }, RegistryValueKind.MultiString);
        log.Add("[OK] Antes: " + (antes.Length == 0 ? "(vacío)" : string.Join(", ", antes)) + ". Ahora: kbdclass.");
        log.Add("[! ] Reinicia la PC para que se aplique.");
    }
    public static void Servicios(List<string> log)
    {
        int n = 0;
        foreach (string s in Diag.Servicios)
        {
            object v = Reg.Leer("HKLM", Diag.RutaServ + s, "Start");
            if (v is int && (int)v == 4) { Reg.Poner("HKLM", Diag.RutaServ + s, "Start", 3, RegistryValueKind.DWord); log.Add("[OK] Activado: " + s); n++; }
        }
        log.Add(n == 0 ? "[OK] Ya estaban todos activos." : "[! ] Reinicia la PC para que se aplique.");
    }
    static void PuntoRestauracion(List<string> log)
    {
        UI.Espera("Creando un punto de restauración por seguridad. Puede tardar un par de minutos...");
        try
        {
            using (ManagementClass c = new ManagementClass(@"\\.\root\default:SystemRestore"))
            {
                int r = Convert.ToInt32(c.InvokeMethod("CreateRestorePoint", new object[] { "Doctor Teclado", 10, 100 }));
                log.Add(r == 0 ? "[OK] Punto de restauración creado." : "[! ] No se creó punto de restauración (código " + r + "). Sigo de todos modos.");
            }
        }
        catch (Exception e) { log.Add("[! ] No se creó punto de restauración: " + e.Message + " Sigo de todos modos."); }
    }
    public static void Reinstalar(List<string> log)
    {
        PuntoRestauracion(log);
        UI.Espera("Reinstalando. El teclado se apagará unos segundos...");
        Guid g = new Guid(Diag.ClaseTeclado);
        IntPtr h = Win.SetupDiGetClassDevs(ref g, null, IntPtr.Zero, 2);
        if (h == (IntPtr)(-1)) { log.Add("[!!] " + ErrWin()); return; }
        int bien = 0;
        try
        {
            Win.DEVINFO d = new Win.DEVINFO(); d.size = Marshal.SizeOf(typeof(Win.DEVINFO));
            for (uint i = 0; Win.SetupDiEnumDeviceInfo(h, i, ref d); i++)
            {
                StringBuilder id = new StringBuilder(400); int x;
                Win.SetupDiGetDeviceInstanceId(h, ref d, id, 400, out x);
                if (Win.SetupDiCallClassInstaller(5, h, ref d)) { bien++; log.Add("[OK] Quitado: " + id); }
                else log.Add("[!!] No se pudo quitar " + id + ": " + ErrWin());
            }
        }
        finally
        {
            Win.SetupDiDestroyDeviceInfoList(h);
            bool ok = BuscarHw();
            log.Add(ok ? "[OK] Windows está instalando el teclado otra vez." : "[!!] No pude pedir la búsqueda: reinicia la PC y Windows lo instalará solo.");
        }
        if (bien == 0) log.Add("[! ] No había ningún teclado conectado que reinstalar.");
        Thread.Sleep(5000);
        log.Add("[! ] Si en un minuto no responde, reinicia la PC desde Inicio con el mouse.");
    }
    public static void Generico(List<string> log)
    {
        PuntoRestauracion(log);
        UI.Espera("Instalando el controlador de Microsoft...");
        string inf = Path.Combine(Environment.GetEnvironmentVariable("WINDIR"), @"inf\keyboard.inf");
        List<string> ids = new List<string>();
        foreach (Disp d in Diag.Dispositivos("ClassGuid='" + Diag.ClaseTeclado + "'"))
        {
            List<string> suyos = new List<string>();
            suyos.AddRange(Reg.Lista("HKLM", @"SYSTEM\CurrentControlSet\Enum\" + d.Id, "HardwareID"));
            suyos.AddRange(Reg.Lista("HKLM", @"SYSTEM\CurrentControlSet\Enum\" + d.Id, "CompatibleIDs"));
            string hallado = null;
            foreach (string s in suyos)
            {
                string u = s.ToUpperInvariant();
                if (u == "HID_DEVICE_SYSTEM_KEYBOARD" || u == "*PNP0303" || u == "*PNP030B") { hallado = u; break; }
            }
            if (hallado == null) log.Add("[! ] " + d.Nombre + " no acepta el controlador genérico.");
            else if (!ids.Contains(hallado)) ids.Add(hallado);
        }
        foreach (string id in ids)
        {
            bool re;
            if (Win.UpdateDriverForPlugAndPlayDevicesW(IntPtr.Zero, id, inf, 1, out re)) log.Add("[OK] Controlador de Microsoft instalado (" + id + ")." + (re ? " Reinicia la PC." : ""));
            else log.Add("[!!] " + id + ": " + ErrWin());
        }
    }
    public static void QuitarMapa(List<string> log)
    {
        if (Mapa.Leer().Count == 0) { log.Add("[OK] No había teclas reasignadas."); return; }
        Reg.Quitar("HKLM", Mapa.Ruta, Mapa.Nombre);
        log.Add("[OK] Mapa de teclas borrado."); log.Add("[! ] Reinicia la PC para que se aplique.");
    }
    public static void Sfc(List<string> log)
    {
        Process.Start("cmd.exe", "/c title Reparando Windows & sfc /scannow & pause");
        log.Add("[OK] Se abrió otra ventana. Espera a que llegue al 100% y luego reinicia.");
    }
}

// ===================================================================
//  PROGRAMA
// ===================================================================
static class App
{
    public static bool Admin;
    static string aviso = "";
    static List<Hallazgo> ultimo;
    static List<string> ultimaPrueba;
    const string Run = @"Software\Microsoft\Windows\CurrentVersion\Run";
    static string FiltroExe { get { return Path.Combine(Datos.Dir, "FiltroTeclado.exe"); } }

#if !TEST
    static void Main(string[] args)
    {
        if (Win.Es)
        {
            try { Admin = new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator); } catch (Exception) { }
            string yo = Environment.UserDomainName + "\\" + Environment.UserName;
            if (!Admin && args.Length == 0)
            {
                try
                {
                    ProcessStartInfo i = new ProcessStartInfo(Process.GetCurrentProcess().MainModule.FileName, "\"" + yo + "\"");
                    i.Verb = "runas"; i.UseShellExecute = true;
                    Process.Start(i); return;
                }
                catch (System.ComponentModel.Win32Exception) { aviso = "Sin permiso de administrador: algunas soluciones no estarán disponibles."; }
            }
            if (args.Length > 0 && !string.Equals(args[0], yo, StringComparison.OrdinalIgnoreCase))
                aviso = "Ojo: estás usando la cuenta " + yo + ". Idioma, teclas filtro y el filtro anti doble letra se aplican a ESA cuenta.";
        }
        UI.Iniciar();
        Principal();
        Console.ResetColor(); Console.Clear();
    }
#endif
    static void Principal()
    {
        string[] ops = {
            "Diagnóstico automático", "¿Qué le pasa a mi teclado? (te voy guiando)", "Probar teclas en vivo",
            "Arreglar todo lo que se detecte", "Soluciones una por una", "Filtro anti doble letra",
            "Reasignar o bloquear una tecla dañada", "Abrir teclado en pantalla", "Guardar reporte en el escritorio", "Deshacer todos los cambios" };
        string[] ay = {
            "Revisa controlador, servicios, filtros, idioma y ajustes. No cambia nada.",
            "Eliges el síntoma y te digo qué hacer, en orden.",
            "Mira cuáles teclas responden, cuáles escriben doble y cuáles están pegadas.",
            "Hace el diagnóstico y aplica solo las soluciones que hacen falta. Antes te enseña la lista.",
            "Todas las soluciones, para aplicar la que quieras.",
            "Programa chiquito que corre junto al reloj y frena las letras repetidas de teclas gastadas.",
            "Pasa la función de una tecla rota a otra que no uses, o apaga una que se aprieta sola.",
            "Para escribir con el mouse mientras arreglas el teclado.",
            "Archivo de texto con el diagnóstico, para pedir ayuda.",
            "Regresa a como estaba antes de usar este programa." };
        while (true)
        {
            string intro = "   ___________________________________\n  | [Q][W][E][R][T][Y][U][I][O][P]    |     Tu teclado, revisado y arreglado.\n  |  [A][S][D][F][G][H][J][K][L][Ñ]   |     Puedes usar todo solo con el mouse.\n  |   [Z][X][C][V][B][N][M]  [_____]  |\n  |___________________________________|";
            if (aviso != "") intro += "\n" + aviso;
            int k = UI.Menu("Menú principal", intro, ops, ay, "Salir");
            if (k < 0) return;
            try { Opcion(k); }
            catch (Exception e) { UI.Pagina("Error", new List<string>(new string[] { "[!!] Algo falló: " + e.Message, "", "El programa sigue abierto; puedes intentar otra opción." })); }
        }
    }
    static void Diagnosticar() { UI.Espera("Revisando tu teclado..."); ultimo = Diag.Correr(); }
    static void Opcion(int k)
    {
        if (k == 0) { Diagnosticar(); UI.Pagina("Diagnóstico", Diag.Lineas(ultimo)); }
        if (k == 1) Asistente();
        if (k == 2) { ultimaPrueba = Prueba.Correr(); UI.Pagina("Resultado de la prueba", ultimaPrueba); }
        if (k == 3) ArreglarTodo();
        if (k == 4) UnaPorUna();
        if (k == 5) MenuFiltro();
        if (k == 6) Reasignar();
        if (k == 7) Process.Start(Path.Combine(Environment.SystemDirectory, "osk.exe"));
        if (k == 8) Reporte();
        if (k == 9) Deshacer();
    }
    static void ArreglarTodo()
    {
        Diagnosticar();
        List<Fix> l = new List<Fix>();
        foreach (Fix f in Fix.Todos) foreach (Hallazgo h in ultimo) if (h.Fix == f.Id && f.Auto && !l.Contains(f)) l.Add(f);
        if (l.Count == 0)
        {
            List<string> r = new List<string>(new string[] { "[OK] No encontré nada roto en Windows que se arregle solo.", "", "Si tu teclado sigue fallando, probablemente es el teclado mismo. Usa 'Probar teclas en vivo' para confirmarlo o '¿Qué le pasa a mi teclado?' para ver qué hacer.", "" });
            r.AddRange(Diag.Lineas(ultimo)); UI.Pagina("Arreglar todo", r); return;
        }
        string t = "Voy a hacer esto:\n";
        foreach (Fix f in l) t += "\n  * " + f.Nombre;
        t += "\n\nLos ajustes se respaldan para poder deshacerlos.";
        if (UI.Confirmar("Arreglar todo", t, "Sí, arréglalo")) UI.Pagina("Listo", Fix.Aplicar(l));
    }
    static void Uno(string id)
    {
        Fix f = Fix.Buscar(id);
        if (!UI.Confirmar(f.Nombre, f.Ayuda, "Aplicar")) return;
        List<Fix> l = new List<Fix>(); l.Add(f);
        UI.Pagina(f.Nombre, Fix.Aplicar(l));
    }
    static void UnaPorUna()
    {
        string[] n = new string[Fix.Todos.Length], a = new string[n.Length];
        for (int i = 0; i < n.Length; i++) { n[i] = Fix.Todos[i].Nombre; a[i] = Fix.Todos[i].Ayuda; }
        int k;
        while ((k = UI.Menu("Soluciones", "", n, a, "Volver")) >= 0) Uno(Fix.Todos[k].Id);
    }

    // síntoma, consejo, acciones ("@" = pantalla propia)
    static readonly string[][] Sint = {
        new string[] { "No funciona nada", "1. Desconéctalo y ponlo en otro puerto, directo a la PC (sin hub). En Windows 7 usa un puerto NEGRO: los azules (USB 3.0) pueden no tener controlador.\n2. Al prender la PC entra al BIOS (Supr, F2 o F10). Si ahí SI funciona, la falla es de Windows: usa las opciones de abajo. Si ahí tampoco, es el teclado, el cable o el puerto.\n3. Si es de laptop: apágala, quita cargador y batería, deja apretado el botón de prender 30 segundos y prueba.", "rescan", "reinstalar", "filtros", "servicios" },
        new string[] { "Algunas teclas no funcionan", "Primero prueba las teclas en vivo. Si una no llega, es física: apaga la PC, sopla con aire comprimido, levanta la tecla si se puede y limpia con alcohol isopropílico. Si fallan varias juntas (una fila o un grupo) suele ser líquido o el cable flex de la laptop.", "@prueba", "@reasignar", "accesibilidad" },
        new string[] { "Escribe doble o repite letras", "Es un contacto gastado o sucio. Límpialo, y mientras tanto usa el filtro: frena el rebote sin tocar tu forma de escribir.", "@prueba", "@filtro", "velocidad" },
        new string[] { "Una tecla se aprieta sola o quedó pegada", "Primero suéltala por software. Si vuelve, está atorada o mojada: bloquéala para poder usar la PC y límpiala.", "soltar", "accesibilidad", "@prueba", "@reasignar" },
        new string[] { "Salen símbolos que no son (@, Ñ, acentos)", "El idioma del teclado no coincide con tus teclas. Pudo cambiar solo al apretar Alt+Shift.", "idioma", "mapa" },
        new string[] { "Salen números en vez de letras", "Bloq Num está encendido en una laptop sin teclado numérico.", "num" },
        new string[] { "Tarda en escribir o hay que dejar apretado", "Casi siempre son las 'Teclas filtro', que se activan al dejar Shift derecho apretado 8 segundos.", "accesibilidad", "velocidad" },
        new string[] { "Se desconecta solo", "Prueba otro puerto y otro cable, sin hub. Si es inalámbrico cambia las pilas y acerca el receptor.", "energia", "reinstalar" },
        new string[] { "Es inalámbrico o Bluetooth y no conecta", "Cambia las pilas, revisa el botón de encendido y aprieta el botón de conectar del teclado y del receptor. Si es Bluetooth: Inicio > Dispositivos e impresoras > quítalo y agrégalo de nuevo.", "rescan", "energia", "reinstalar" },
        new string[] { "Falló después de instalar un programa", "Desinstala ese programa. Si sigue igual, limpia lo que dejó en el controlador. También puedes usar Restaurar sistema a una fecha anterior.", "filtros", "generico", "mapa", "sfc" },
        new string[] { "La tecla Windows no funciona", "Muchos teclados gamer tienen 'modo juego' (Fn + Windows, o un botón con candado). Apágalo primero.", "@prueba", "mapa" },
        new string[] { "Le cayó líquido", "Desconéctalo YA (si es laptop: apágala, quita cargador y batería). Voltéalo, déjalo secar al menos 48 horas y no uses secadora caliente. Si fue refresco o café, hay que limpiar con alcohol isopropílico. En laptop, mejor llévala a revisar: puede llegar a la tarjeta madre.", "@prueba", "@reasignar" },
    };
    static void Asistente()
    {
        string[] n = new string[Sint.Length];
        for (int i = 0; i < n.Length; i++) n[i] = Sint[i][0];
        int k;
        while ((k = UI.Menu("¿Qué le pasa?", "Elige lo que más se parezca:", n, null, "Volver")) >= 0)
        {
            string[] s = Sint[k];
            string[] ops = new string[s.Length - 2], ay = new string[s.Length - 2];
            for (int i = 2; i < s.Length; i++)
            {
                Fix f = Fix.Buscar(s[i]);
                ops[i - 2] = f != null ? f.Nombre : s[i] == "@prueba" ? "Probar teclas en vivo" : s[i] == "@filtro" ? "Filtro anti doble letra" : "Reasignar o bloquear tecla";
                ay[i - 2] = f != null ? f.Ayuda : "";
            }
            int j;
            while ((j = UI.Menu(s[0], s[1] + "\n\nPrueba en este orden:", ops, ay, "Volver")) >= 0)
            {
                string id = s[j + 2];
                if (id == "@prueba") Opcion(2); else if (id == "@filtro") MenuFiltro(); else if (id == "@reasignar") Reasignar(); else Uno(id);
            }
        }
    }

    // ---- filtro residente ----
    static bool FiltroCorre() { return Process.GetProcessesByName("FiltroTeclado").Length > 0; }
    static void PararFiltro()
    {
        foreach (Process p in Process.GetProcessesByName("FiltroTeclado")) { try { p.Kill(); p.WaitForExit(3000); } catch (Exception) { } }
    }
    static void InstalarFiltro()
    {
        string nuevo = Path.Combine(Datos.Dir, "FiltroNuevo.exe");
        PararFiltro();
        if (File.Exists(nuevo)) File.Copy(nuevo, FiltroExe, true);
        if (!File.Exists(FiltroExe)) throw new FileNotFoundException("Falta el filtro. Abre otra vez el archivo .bat.");
        if (!File.Exists(Datos.Cfg)) Datos.GuardarCfg(new AntiRebote());
        using (RegistryKey k = Registry.CurrentUser.CreateSubKey(Run)) k.SetValue("FiltroTeclado", "\"" + FiltroExe + "\"");
        Process.Start("explorer.exe", "\"" + FiltroExe + "\"");   // así corre sin permisos de administrador
        for (int i = 0; i < 30 && !FiltroCorre(); i++) Thread.Sleep(100);
        if (!FiltroCorre()) throw new InvalidOperationException("El filtro no arrancó. Revisa si el antivirus lo detuvo.");
    }
    static void QuitarFiltro()
    {
        PararFiltro();
        using (RegistryKey k = Registry.CurrentUser.CreateSubKey(Run)) k.DeleteValue("FiltroTeclado", false);
    }
    static void MenuFiltro()
    {
        while (true)
        {
            AntiRebote a = new AntiRebote(); Datos.LeerCfg(a);
            string bl = a.Bloqueadas.Count == 0 ? "ninguna" : Prueba.Nombres(a.Bloqueadas.Keys);
            int k = UI.Menu("Filtro anti doble letra",
                "Estado: " + (FiltroCorre() ? "ENCENDIDO" : "apagado") + "     Sensibilidad: " + a.Ms + " ms     Teclas bloqueadas: " + bl +
                "\n\nSi una tecla vuelve a bajar en menos de " + a.Ms + " ms se toma como rebote y se ignora. Queda junto al reloj y arranca con Windows. No filtra dentro de programas abiertos como administrador, y algunos juegos leen el teclado directo y no lo notan. Si un juego con antitrampas se queja, ciérralo desde su icono.",
                new string[] { "Encender (y arrancar con Windows)", "Apagar y quitar del arranque", "Filtrar más (+10 ms)", "Filtrar menos (-10 ms)", "Desbloquear todas las teclas" },
                new string[] { "", "", "Súbelo si todavía salen letras dobles.", "Bájalo si se come letras al escribir rápido.", "" }, "Volver");
            if (k < 0) return;
            if (k == 0) { UI.Espera("Encendiendo filtro..."); InstalarFiltro(); }
            if (k == 1) QuitarFiltro();
            if (k == 2) { a.Ms = Math.Min(150, a.Ms + 10); Datos.GuardarCfg(a); }
            if (k == 3) { a.Ms = Math.Max(5, a.Ms - 10); Datos.GuardarCfg(a); }
            if (k == 4) { a.Bloqueadas.Clear(); Datos.GuardarCfg(a); }
        }
    }
    static void Reasignar()
    {
        string est = "";
        foreach (KeyValuePair<int, int> p in Mapa.Leer()) est += "\n  * " + Teclas.Nombre(p.Key) + (p.Value == 0 ? " no hace nada" : " funciona como " + Teclas.Nombre(p.Value));
        int k = UI.Menu("Reasignar o bloquear", "Reasignadas ahora:" + (est == "" ? " ninguna" : est),
            new string[] { "Pasar la función de una tecla rota a otra", "Bloquear una tecla ahora mismo", "Bloquear una tecla para siempre", "Quitar todas las reasignaciones" },
            new string[] { "Ejemplo: se rompió la E y no usas Bloq Despl: esa tecla escribirá E. Pide reiniciar.", "Usa el filtro residente. Sin reiniciar. Ideal si una tecla se aprieta sola.", "La apaga desde Windows, sin programa abierto. Pide reiniciar. Se puede deshacer.", "" }, "Volver");
        if (k < 0) return;
        if (k == 3) { Uno("mapa"); return; }
        if (k != 1 && !Admin) { UI.Pagina("Reasignar", new List<string>(new string[] { "[!!] Necesita permiso de administrador. Cierra y abre el programa aceptando el permiso." })); return; }
        int a = UI.ElegirTecla("Elige la tecla", k == 0 ? "PASO 1 de 2: ¿cuál es la tecla ROTA?" : "¿Qué tecla quieres bloquear?");
        if (a < 0) return;
        List<string> r = new List<string>();
        if (k == 1)
        {
            AntiRebote c = new AntiRebote(); Datos.LeerCfg(c); c.Bloqueadas[a] = true; Datos.GuardarCfg(c);
            if (!FiltroCorre()) { UI.Espera("Encendiendo filtro..."); InstalarFiltro(); }
            r.Add("[OK] Bloqueada: " + Teclas.Nombre(a) + ". Se aplica en 2 segundos."); r.Add("Para regresarla: Filtro anti doble letra > Desbloquear todas las teclas.");
        }
        else
        {
            int b = 0;
            if (k == 0) { b = UI.ElegirTecla("Elige la sustituta", "PASO 2 de 2: ¿qué tecla que NO uses hará de '" + Teclas.Nombre(a) + "'? Perderá su función original."); if (b < 0) return; }
            if (a == b) { UI.Pagina("Reasignar", new List<string>(new string[] { "[! ] Elegiste la misma tecla dos veces. No cambié nada." })); return; }
            if (a == 0xE11D || b == 0xE11D) { UI.Pagina("Reasignar", new List<string>(new string[] { "[! ] Windows no permite reasignar la tecla Pausa. Elige otra." })); return; }
            if (k == 0) { Mapa.Agregar(b, a); r.Add("[OK] " + Teclas.Nombre(b) + " ahora funcionará como " + Teclas.Nombre(a) + "."); }
            else { Mapa.Agregar(a, 0); r.Add("[OK] " + Teclas.Nombre(a) + " quedará apagada."); }
            r.Add("[! ] Reinicia la PC para que se aplique.");
        }
        UI.Pagina("Listo", r);
    }
    static void Reporte()
    {
        Diagnosticar();
        List<string> l = new List<string>();
        l.Add("REPORTE DOCTOR TECLADO  " + DateTime.Now.ToString("yyyy-MM-dd HH:mm"));
        l.Add("Sistema: " + Environment.OSVersion.VersionString + (IntPtr.Size == 8 ? " (64 bits)" : " (32 bits)"));
        l.Add("Administrador: " + (Admin ? "sí" : "no") + "   Filtro: " + (FiltroCorre() ? "encendido" : "apagado"));
        l.Add(""); l.AddRange(Diag.Lineas(ultimo));
        l.Add("");
        if (ultimaPrueba != null) l.AddRange(ultimaPrueba); else l.Add("(No se hizo la prueba de teclas en vivo)");
        l.Add(""); l.Add("== Datos técnicos ==");
        try { foreach (Disp d in Diag.Dispositivos("ClassGuid='" + Diag.ClaseTeclado + "'")) l.Add(d.Nombre + " | " + d.Id + " | código " + d.Error); } catch (Exception e) { l.Add(e.Message); }
        l.Add("UpperFilters: " + string.Join(", ", Reg.Lista("HKLM", Diag.RutaClase, "UpperFilters")));
        string f = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Desktop), "ReporteTeclado.txt");
        List<string> todo = new List<string>();
        foreach (string s in l) todo.AddRange(s.Split('\n'));
        File.WriteAllLines(f, todo.ToArray(), Encoding.UTF8);
        l.Insert(0, "[OK] Guardado en: " + f); l.Insert(1, "");
        UI.Pagina("Reporte", l);
    }
    static void Deshacer()
    {
        if (!UI.Confirmar("Deshacer", "Regresa todos los ajustes que cambió este programa a como estaban, y quita el filtro del arranque.\n\nLa reinstalación del controlador no se deshace aquí: para eso está Restaurar sistema (punto 'Doctor Teclado').", "Sí, deshacer")) return;
        List<string> e = new List<string>(), r = new List<string>();
        QuitarFiltro();
        r.Add("[OK] Filtro apagado y fuera del arranque.");
        int n = Reg.Restaurar(e);
        Arreglos.RefrescarVivo();
        r.Add("[OK] Ajustes regresados: " + n);
        string en = Path.Combine(Datos.Dir, "energia.txt");
        if (File.Exists(en)) { try { Arreglos.PonerEnergia(1); File.Delete(en); r.Add("[OK] Ahorro de energía USB como viene de fábrica."); } catch (Exception x) { e.Add(x.Message); } }
        foreach (string s in e) r.Add("[!!] " + s);
        r.Add("[! ] Reinicia la PC para que todo se aplique.");
        UI.Pagina("Deshacer", r);
    }
}
#endif
