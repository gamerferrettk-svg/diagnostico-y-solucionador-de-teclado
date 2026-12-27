// Pruebas de la logica con un registro simulado. SOLO en Linux con Mono:
//   cp DoctorTeclado.bat /tmp/src.cs
//   mcs -langversion:3 -codepage:utf8 -d:TEST -r:System.Drawing -r:System.Windows.Forms -r:System.Management -out:/tmp/t.exe /tmp/src.cs pruebas/Pruebas.cs
//   HOME=$(mktemp -d) MONO_REGISTRY_PATH=$(mktemp -d) mono /tmp/t.exe
using System;using System.Collections.Generic;using Microsoft.Win32;using System.IO;
static class T{static int mal;static void A(bool b,string n){Console.WriteLine((b?"ok   ":"FALLA ")+n);if(!b)mal++;}
static int Main(){
 if(Win.Es){Console.WriteLine("Solo para Mono en Linux: en Windows cambiaria el registro real.");return 1;}
 AntiRebote a=new AntiRebote();
 A(!a.Tragar(30,true,1000)&&!a.Tragar(30,false,1080),"pulsacion normal");
 A(a.Tragar(30,true,1090)&&a.Tragar(30,false,1100),"rebote tragado (bajar y soltar)");
 A(!a.Tragar(30,true,1250)&&!a.Tragar(30,false,1300),"doble letra real pasa");
 A(!a.Tragar(31,true,1301),"otra tecla rapida pasa");
 A(a.Tragar(30,true,1310)&&!a.Tragar(30,true,1600)&&!a.Tragar(30,false,1700),"rebote y luego sostenida: vive y se suelta");
 A(!a.Tragar(40,true,1)&&!a.Tragar(40,true,20)&&!a.Tragar(40,true,50),"repeticion automatica pasa");
 a.Tragar(50,true,4294967200);a.Tragar(50,false,4294967290);A(a.Tragar(50,true,5),"vuelta del reloj");
 a.Bloqueadas[60]=true;A(a.Tragar(60,true,9)&&!a.Tragar(60,false,10),"bloqueada");
 a.Ms=70;Datos.GuardarCfg(a);AntiRebote c=new AntiRebote();Datos.LeerCfg(c);A(c.Ms==70&&c.Bloqueadas.ContainsKey(60),"config ida y vuelta");
 Dictionary<int,int> m=new Dictionary<int,int>();m[0x3A]=0x1D;m[0xE05B]=0;
 A(BitConverter.ToString(Mapa.Codificar(m))=="00-00-00-00-00-00-00-00-03-00-00-00-1D-00-3A-00-00-00-5B-E0-00-00-00-00","Scancode Map = ejemplo de Microsoft");
 A(Mapa.Decodificar(Mapa.Codificar(m))[0xE05B]==0&&Mapa.Decodificar(Mapa.Codificar(m)).Count==2,"mapa ida y vuelta");
 A(Teclas.Normalizar(0xA2,541,0)==-1&&Teclas.Normalizar(0x90,0x45,1)==0x45&&Teclas.Normalizar(0x13,0x45,0)==0xE11D&&Teclas.Normalizar(0xA1,0x36,1)==0x36&&Teclas.Normalizar(0x26,0x48,1)==0xE048,"codigos especiales");
 Dictionary<int,bool> u=new Dictionary<int,bool>();bool dup=false;foreach(Tecla t in Teclas.Todas){dup|=u.ContainsKey(t.Id);u[t.Id]=true;}A(!dup,"teclas sin repetir: "+u.Count);
 // registro
 RegistryKey k=Registry.CurrentUser.CreateSubKey(@"Control Panel\Accessibility\StickyKeys");k.SetValue("Flags","511");
 Registry.CurrentUser.CreateSubKey(@"Control Panel\Accessibility\Keyboard Response").SetValue("Flags","127");
 RegistryKey cl=Registry.LocalMachine.CreateSubKey(Diag.RutaClase);cl.SetValue("UpperFilters",new string[]{"malo","kbdclass"},RegistryValueKind.MultiString);
 Registry.LocalMachine.CreateSubKey(Diag.RutaServ+"kbdhid").SetValue("Start",4,RegistryValueKind.DWord);
 RegistryKey pl=Registry.CurrentUser.CreateSubKey(@"Keyboard Layout\Preload");pl.SetValue("1","00000409");pl.SetValue("2","0000080a");
 Registry.CurrentUser.CreateSubKey(@"Keyboard Layout\Substitutes").SetValue("0000080a","0000040a");
 string f="";foreach(Hallazgo h in Diag.Correr())f+=h.Nivel+":"+h.Fix+" ";Console.WriteLine(f);
 A(f.Contains("2:filtros")&&f.Contains("2:servicios")&&f.Contains("2:accesibilidad"),"diagnostico detecta fallas");
 List<string> l=new List<string>();Arreglos.Accesibilidad(l);Arreglos.Filtros(l);Arreglos.Servicios(l);Idioma.Poner(0);Mapa.Agregar(0x46,0x12);Mapa.Agregar(0x3A,0);Arreglos.Velocidad(l);
 A((string)Reg.Leer("HKCU",@"Control Panel\Accessibility\StickyKeys","Flags")=="506","sticky apagado, demas banderas intactas");
 A(Idioma.Actuales()[0].StartsWith("Español latino")&&Idioma.Actuales().Count==2,"idioma puesto");
 f="";foreach(Hallazgo h in Diag.Correr())if(h.Nivel==2)f+=h.Fix+h.Txt+";";Console.WriteLine("graves restantes: "+f);
 A(!f.Contains("filtros")&&!f.Contains("servicios")&&!f.Contains("accesib"),"arreglado");A(Mapa.Leer().Count==2,"mapa acumulado");
 List<string> e=new List<string>();int n=Reg.Restaurar(e);
 A(e.Count==0&&(string)Reg.Leer("HKCU",@"Control Panel\Accessibility\StickyKeys","Flags")=="511"&&Reg.Lista("HKLM",Diag.RutaClase,"UpperFilters")[0]=="malo"&&Mapa.Leer().Count==0&&(string)Reg.Leer("HKCU",@"Keyboard Layout\Preload","1")=="00000409"&&Reg.Leer("HKCU",@"Control Panel\Keyboard","KeyboardDelay")==null&&(string)Reg.Leer("HKCU",@"Keyboard Layout\Substitutes","0000080a")=="0000040a"&&(int)Reg.Leer("HKLM",Diag.RutaServ+"kbdhid","Start")==4,"deshacer regresa todo ("+n+")");
 A(!File.Exists(Reg.Archivo),"respaldo limpio");
 Prueba p=new Prueba();foreach(int[] x in new int[][]{new int[]{30,1,100},new int[]{30,0,150},new int[]{30,1,160},new int[]{31,1,200}}){Pulso q=new Pulso();q.Id=x[0];q.Baja=x[1]==1;q.T=(uint)x[2];p.Recibir(q);}p.Revisar(9000);
 A(p.Dobles.ContainsKey(30)&&p.Pegadas.ContainsKey(31),"prueba detecta doble y pegada");
 foreach(Fix x in Fix.Todos)A(x.Hacer!=null,"fix "+x.Id);
 Console.WriteLine("FALLAS: "+mal);return mal;}}
