using System;
using System.Diagnostics;
using System.Runtime.InteropServices;

[ComVisible(true), Guid("41C4AF67-6D69-4C6F-879B-6F6E37A9D7D1"), ClassInterface(ClassInterfaceType.None)]
public sealed class ZeeConvertCommand : IExplorerCommand
{
    public int GetTitle(IShellItemArray items, out IntPtr title) { title = Marshal.StringToCoTaskMemUni("Convert with ZeeConvert-AIO"); return 0; }
    public int GetIcon(IShellItemArray items, out IntPtr icon) { icon = IntPtr.Zero; return unchecked((int)0x80004001); }
    public int GetToolTip(IShellItemArray items, out IntPtr tip) { tip = IntPtr.Zero; return unchecked((int)0x80004001); }
    public int GetCanonicalName(out Guid guid) { guid = new Guid("41C4AF67-6D69-4C6F-879B-6F6E37A9D7D1"); return 0; }
    public int GetState(IShellItemArray items, IntPtr bind, bool ok, out uint state) { state = 0; return 0; }
    public int Invoke(IShellItemArray items, IntPtr bind)
    {
        try {
            uint count; items.GetCount(out count); if (count != 1) return 0;
            IShellItem item; items.GetItemAt(0, out item); IntPtr ptr;
            item.GetDisplayName(0x80058000, out ptr);
            string path = Marshal.PtrToStringUni(ptr); Marshal.FreeCoTaskMem(ptr);
            string script = System.IO.Path.Combine(System.IO.Path.GetDirectoryName(typeof(ZeeConvertCommand).Assembly.Location), "ZeeConvert-AIO.ps1");
            var psi = new ProcessStartInfo("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File \"" + script + "\" -Chooser -Path \"" + path + "\"") { UseShellExecute = false, CreateNoWindow = true };
            Process.Start(psi); return 0;
        } catch { return unchecked((int)0x80004005); }
    }
    public int GetFlags(out uint flags) { flags = 0; return 0; }
    public int EnumSubCommands(out IntPtr commands) { commands = IntPtr.Zero; return unchecked((int)0x80004001); }
}

[ComImport, Guid("A08CE4D0-FA25-44AB-B57C-C7B1C323E0B9"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IExplorerCommand
{
    [PreserveSig] int GetTitle(IShellItemArray items, out IntPtr title);
    [PreserveSig] int GetIcon(IShellItemArray items, out IntPtr icon);
    [PreserveSig] int GetToolTip(IShellItemArray items, out IntPtr tip);
    [PreserveSig] int GetCanonicalName(out Guid guid);
    [PreserveSig] int GetState(IShellItemArray items, IntPtr bind, [MarshalAs(UnmanagedType.Bool)] bool ok, out uint state);
    [PreserveSig] int Invoke(IShellItemArray items, IntPtr bind);
    [PreserveSig] int GetFlags(out uint flags);
    [PreserveSig] int EnumSubCommands(out IntPtr commands);
}

[ComImport, Guid("B63EA76D-1F85-456F-A19C-48159EFA858B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IShellItemArray
{
    void BindToHandler(IntPtr bind, ref Guid handler, ref Guid iid, out IntPtr result);
    void GetPropertyStore(uint flags, ref Guid iid, out IntPtr result);
    void GetPropertyDescriptionList(IntPtr key, ref Guid iid, out IntPtr result);
    void GetAttributes(uint flags, uint mask, out uint attributes);
    void GetCount(out uint count);
    void GetItemAt(uint index, out IShellItem item);
}

[ComImport, Guid("43826D1E-E718-42EE-BC55-A1E261C37BFE"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IShellItem
{
    void BindToHandler(IntPtr bind, ref Guid handler, ref Guid iid, out IntPtr result);
    void GetParent(out IShellItem parent);
    void GetDisplayName(uint name, out IntPtr value);
}
