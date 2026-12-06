param([switch]$FullHeal, [switch]$ReadHealth, [switch]$LockHealth, [switch]$ReadMoney, [switch]$ReadStats, [int]$CurrentBalance = -1)

$ErrorActionPreference = 'Stop'
Add-Type @'
using System;
using System.Collections.Generic;
using System.Linq;
using System.ComponentModel;
using System.Runtime.InteropServices;

public sealed class Zs2Chess {
    public const string Start = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -";
    public const string Match = "rnbqkbnr/ppp1pppp/8/3p4/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq e3";
    readonly char[] board;
    readonly string rights;
    readonly int ep;
    public readonly bool White;
    static readonly int[] Directions = { -17,-16,-15,-1,1,15,16,17 };
    static readonly int[] Knight = { -33,-31,-18,-14,14,18,31,33 };

    public Zs2Chess(string fen) {
        var parts = fen.Trim().Split(new[]{' '}, StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length < 4 || (parts[1] != "w" && parts[1] != "b")) throw new ArgumentException("Enter a valid FEN position.");
        board = new char[128]; rights = parts[2]; White = parts[1] == "w";
        ep = parts[3] == "-" ? -1 : Square(parts[3]);
        if (ep < 0 && parts[3] != "-") throw new ArgumentException("Invalid en passant square.");
        var ranks = parts[0].Split('/');
        if (ranks.Length != 8) throw new ArgumentException("A FEN position needs eight ranks.");
        int kings = 0, blackKings = 0;
        for (int r=0;r<8;r++) {
            int f=0;
            foreach(char p in ranks[7-r]) {
                if(p>='1'&&p<='8'){f+=p-'0';continue;}
                if(f>=8||"PNBRQKpnbrqk".IndexOf(p)<0)throw new ArgumentException("Invalid FEN board.");
                board[r*16+f++]=p;
                if(p=='K')kings++;
                if(p=='k')blackKings++;
            }
            if(f!=8)throw new ArgumentException("Each rank needs eight squares.");
        }
        if(kings!=1||blackKings!=1)throw new ArgumentException("The board needs one king per side.");
    }
    Zs2Chess(char[] b,bool white,string castling,int pass){board=b;White=white;rights=castling;ep=pass;}
    static bool Valid(int s){return s>=0&&(s&0x88)==0;}
    static bool IsWhite(char p){return p>='A'&&p<='Z';}
    public static int Square(string s){return s.Length==2&&s[0]>='a'&&s[0]<='h'&&s[1]>='1'&&s[1]<='8' ? (s[1]-'1')*16+s[0]-'a' : -1;}
    public static string Name(int s){return ""+(char)('a'+s%16)+(char)('1'+s/16);}
    public char Piece(string square){int s=Square(square);return Valid(s)?board[s]:'\0';}
    static int Code(int from,int to){return from*128+to;}
    public static string MoveName(int move){return Name(move/128)+Name(move%128);}
    bool Attacked(int s,bool white) {
        foreach(int d in Knight){int a=s+d;if(Valid(a)&&board[a]==(white?'N':'n'))return true;}
        foreach(int d in Directions){
            bool diagonal=Math.Abs(d)==15||Math.Abs(d)==17;
            for(int a=s+d,step=1;Valid(a);a+=d,step++){
                char p=board[a];if(p=='\0')continue;
                if(IsWhite(p)==white){
                    char k=char.ToUpperInvariant(p);
                    if(k=='Q'||(diagonal?k=='B':k=='R')||(step==1&&(k=='K'||(k=='P'&&diagonal&&(white?d<0:d>0)))))return true;
                }
                break;
            }
        }
        return false;
    }
    bool Check(bool white){return Attacked(Array.IndexOf(board,white?'K':'k'),!white);}
    IEnumerable<int> Pseudo() {
        for(int s=0;s<128;s++){
            if(!Valid(s)||board[s]=='\0'||IsWhite(board[s])!=White)continue;
            char p=char.ToUpperInvariant(board[s]);
            if(p=='P'){
                int d=White?16:-16;
                if(Valid(s+d)&&board[s+d]=='\0'){
                    yield return Code(s,s+d);
                    if(s/16==(White?1:6)&&board[s+2*d]=='\0')yield return Code(s,s+2*d);
                }
                foreach(int a in new[]{s+d-1,s+d+1})
                    if(Valid(a)&&((a==ep&&board[a-d]==(White?'p':'P'))||(board[a]!='\0'&&IsWhite(board[a])!=White&&char.ToUpperInvariant(board[a])!='K')))yield return Code(s,a);
                continue;
            }
            foreach(int d in p=='N'?Knight:Directions){
                bool diagonal=Math.Abs(d)==15||Math.Abs(d)==17;
                if((p=='B'&&!diagonal)||(p=='R'&&diagonal))continue;
                for(int a=s+d;Valid(a);a+=d){
                    char target=board[a];
                    if(target=='\0'||(IsWhite(target)!=White&&char.ToUpperInvariant(target)!='K'))yield return Code(s,a);
                    if(target!='\0'||p=='N'||p=='K')break;
                }
            }
            if(p=='K'&&s==(White?4:116)&&!Check(White)){
                if(rights.Contains(White?"K":"k")&&board[s+3]==(White?'R':'r')&&board[s+1]=='\0'&&board[s+2]=='\0'&&!Attacked(s+1,!White)&&!Attacked(s+2,!White))yield return Code(s,s+2);
                if(rights.Contains(White?"Q":"q")&&board[s-4]==(White?'R':'r')&&board[s-1]=='\0'&&board[s-2]=='\0'&&board[s-3]=='\0'&&!Attacked(s-1,!White)&&!Attacked(s-2,!White))yield return Code(s,s-2);
            }
        }
    }
    Zs2Chess Step(int move,char promotion) {
        int a=move/128,b=move%128;char p=board[a],kind=char.ToUpperInvariant(p);
        var next=(char[])board.Clone();next[a]='\0';next[b]=p;string castle=rights;
        if(kind=='K'){
            castle=White?castle.Replace("K","").Replace("Q",""):castle.Replace("k","").Replace("q","");
            if(Math.Abs(a-b)==2){int rook=b>a?a+3:a-4;next[(a+b)/2]=next[rook];next[rook]='\0';}
        }
        int[] homes={0,7,112,119};string[] flags={"Q","K","q","k"};
        for(int i=0;i<4;i++)if(a==homes[i]||b==homes[i])castle=castle.Replace(flags[i],"");
        if(kind=='P'){
            if(b==ep&&board[b]=='\0')next[b+(White?-16:16)]='\0';
            if(b/16==0||b/16==7)next[b]=White?char.ToUpperInvariant(promotion):char.ToLowerInvariant(promotion);
        }
        return new Zs2Chess(next,!White,castle,kind=='P'&&Math.Abs(a-b)==32?(a+b)/2:-1);
    }
    IEnumerable<int> Legal(){return Pseudo().Where(m=>!Step(m,'q').Check(White));}
    public Zs2Chess Play(string from,string to,string promotion) {
        int a=Square(from),b=Square(to);
        if(!Valid(a)||!Valid(b)||!Legal().Contains(Code(a,b)))throw new ArgumentException("That move is illegal in this position.");
        char p=promotion.Length==1&&"qrbn".Contains(promotion)?promotion[0]:'q';
        return Step(Code(a,b),p);
    }
    static int Value(char p){switch(char.ToUpperInvariant(p)){case 'P':return 100;case 'N':return 320;case 'B':return 335;case 'R':return 500;case 'Q':return 900;default:return 0;}}
    int Evaluate(){
        int score=0;
        for(int i=0;i<128;i++){char p=board[i];if(p=='\0')continue;
            int f=i%16,r=i/16,center=14-Math.Abs(2*f-7)-Math.Abs(2*r-7),rank=IsWhite(p)?r:7-r;
            char kind=char.ToUpperInvariant(p);
            int position=kind=='P'?rank*6+center:kind=='N'||kind=='B'?center*4:0;
            score+=(IsWhite(p)?1:-1)*(Value(p)+position);
        }
        return White?score:-score;
    }
    IEnumerable<int> Ordered(){return Legal().OrderByDescending(m=>Value(board[m%128])*10-Value(board[m/128]));}
    int Search(int depth,int alpha,int beta,int ply){
        if(depth==0)return Evaluate();
        bool seen=false;
        foreach(int move in Ordered()){
            seen=true;int score=-Step(move,'q').Search(depth-1,-beta,-alpha,ply+1);
            if(score>=beta)return score;
            if(score>alpha)alpha=score;
        }
        return seen?alpha:Check(White)?-30000+ply:0;
    }
    public string Best(){
        int best=-1,score=-40000;
        foreach(int move in Ordered()){
            int value=-Step(move,'q').Search(3,-40000,-score,1);
            if(value>score){score=value;best=move;}
        }
        if(best<0)return "";
        int to=best%128;
        return MoveName(best)+(char.ToUpperInvariant(board[best/128])=='P'&&(to/16==0||to/16==7)?"q":"");
    }
}

public static class Zs2Health {
    [DllImport("kernel32", SetLastError = true)]
    static extern IntPtr OpenProcess(uint access, bool inherit, int id);
    [DllImport("kernel32")]
    static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32", SetLastError = true)]
    static extern bool ReadProcessMemory(IntPtr handle, IntPtr address, byte[] data, IntPtr length, out IntPtr read);
    [DllImport("kernel32", SetLastError = true)]
    static extern bool WriteProcessMemory(IntPtr handle, IntPtr address, byte[] data, IntPtr length, out IntPtr written);
    [StructLayout(LayoutKind.Sequential)]
    struct Region {
        public ulong Base, AllocationBase;
        public uint AllocationProtection, Padding;
        public ulong Size;
        public uint State, Protection, Type, EndPadding;
    }
    [DllImport("kernel32")]
    static extern UIntPtr VirtualQueryEx(IntPtr handle, ulong address, out Region region, UIntPtr length);
    [DllImport("kernel32", EntryPoint = "ReadProcessMemory")]
    static extern bool ReadWords(IntPtr handle, ulong address, int[] values, UIntPtr length, out UIntPtr read);
    [DllImport("dwmapi")]
    static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);

    public static void SetDarkTitleBar(IntPtr window) {
        int enabled = 1;
        DwmSetWindowAttribute(window, 20, ref enabled, 4);
    }

    static long[] moneyAddresses;
    static int moneyProcess;
    static long moneyStartTicks;
    static long[] healthAddresses;
    static int healthProcess;
    static long healthStartTicks;
    static long healthStatHeader;
    static long survivalBase;
    static int survivalProcess;
    static long survivalStartTicks;
    static int magazineProcess, magazineCapacity;
    static long magazineStarted;
    static long[] magazineAddresses;
    static long[] magazineIdentity;
    static long magazineAttributeHeader;
    static long chessHeader;
    static int chessProcess;
    static long chessStarted;

    static string ReadChessPosition(IntPtr handle, long header) {
        var fields = ReadBytes(handle, header - 0x30, 0x40);
        if (BitConverter.ToInt32(fields, 0) != 1
            || BitConverter.ToSingle(fields, 4) != 1800
            || BitConverter.ToSingle(fields, 0x10) != 0.8f)
            throw new InvalidOperationException("The chess table is no longer active.");
        long buffer = BitConverter.ToInt64(fields, 0x30);
        int length = BitConverter.ToInt32(fields, 0x38);
        int capacity = BitConverter.ToInt32(fields, 0x3C);
        if (buffer <= 0 || length < 20 || length > 120 || capacity < length || capacity > 256)
            throw new InvalidOperationException("Waiting for a live chess position.");
        var data = ReadBytes(handle, buffer, length * 2);
        if (data[data.Length-1] != 0 || data[data.Length-2] != 0)
            throw new InvalidOperationException("The chess position is being updated.");
        string fen = System.Text.Encoding.Unicode.GetString(data, 0, data.Length-2);
        if (!System.Text.RegularExpressions.Regex.IsMatch(fen,
            @"\A[prnbqkPRNBQK1-8/]+ [wb] (-|[KQkq]+) (-|[a-h][36]) [0-9]+ [0-9]+\z"))
            throw new InvalidOperationException("The chess position did not match the expected format.");
        new Zs2Chess(fen);
        return fen;
    }

    public static string FindChessFeed() {
        chessHeader = 0;
        var games = System.Diagnostics.Process.GetProcessesByName("ZEROSievert2-Win64-Shipping");
        try {
            if (games.Length != 1) throw new InvalidOperationException("Open the bartender chess table in your solo game.");
            var game = games[0];
            var handle = OpenProcess(0x410, false, game.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                var matches = new Dictionary<long,string>();
                var words = new int[262144];
                ulong next = 0;
                Region region;
                while (VirtualQueryEx(handle, next, out region, (UIntPtr)48) != UIntPtr.Zero && region.Size > 0) {
                    next = region.Base + region.Size;
                    if (region.State != 0x1000 || region.Type != 0x20000 || region.Protection != 4) continue;
                    for (ulong address = region.Base; address < next;) {
                        int bytes = (int)Math.Min((ulong)words.Length * 4, next - address);
                        UIntPtr read;
                        if (ReadWords(handle, address, words, (UIntPtr)bytes, out read)) {
                            int count = (int)(read.ToUInt64() / 4);
                            for (int i = 0; i + 15 < count; i++) {
                                if (words[i] != 1 || words[i+1] != 0x44E10000 || words[i+4] != 0x3F4CCCCD
                                    || words[i+14] < 20 || words[i+14] > 120
                                    || words[i+15] < words[i+14] || words[i+15] > 256) continue;
                                long candidate = (long)(address + (ulong)(i+12)*4);
                                try { matches[candidate] = ReadChessPosition(handle, candidate); }
                                catch (Win32Exception) { }
                                catch (InvalidOperationException) { }
                                catch (ArgumentException) { }
                            }
                        }
                        address += (ulong)(address + (ulong)bytes < next ? bytes - 64 : bytes);
                    }
                }
                if (matches.Count != 1)
                    throw new InvalidOperationException("Waiting for one live chess table. Keep the match open in-game.");
                foreach (var match in matches) {
                    chessHeader = match.Key;
                    chessProcess = game.Id;
                    chessStarted = game.StartTime.ToUniversalTime().Ticks;
                    return match.Value;
                }
                throw new InvalidOperationException("The chess table was not found.");
            } finally { CloseHandle(handle); }
        } finally { foreach (var game in games) game.Dispose(); }
    }

    public static System.Threading.Tasks.Task<string> FindChessFeedAsync() {
        return System.Threading.Tasks.Task.Run((Func<string>)FindChessFeed);
    }

    public static string LiveChessPosition() {
        if (chessHeader == 0) throw new InvalidOperationException("Waiting for the chess table.");
        using (var process = System.Diagnostics.Process.GetProcessById(chessProcess)) {
            if (process.StartTime.ToUniversalTime().Ticks != chessStarted)
                throw new InvalidOperationException("The game restarted.");
            IntPtr handle = OpenProcess(0x410, false, process.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try { return ReadChessPosition(handle, chessHeader); }
            finally { CloseHandle(handle); }
        }
    }
    static Dictionary<long, ulong> slotCandidates;
    static HashSet<int> slotQuantities;
    static int slotProcess, slotQuantity;
    static long slotStarted, slotAddress, slotMirror;
    static ulong slotIdentity, slotMirrorIdentity;

    public static void ResetSlot() {
        slotCandidates = null;
        slotQuantities = null;
        slotAddress = 0;
        slotMirror = 0;
    }

    static ulong SlotContext(int[] words, int i) {
        ulong fingerprint = 14695981039346656037UL;
        uint present = 0;
        for (int j = i-3; j <= i+3; j++) {
            if (j == i) continue;
            uint word = (uint)words[j];
            present |= word;
            fingerprint = unchecked((fingerprint ^ word) * 1099511628211UL);
        }
        return present == 0 ? 0 : fingerprint;
    }

    static bool SlotPairMatches(IntPtr handle, long primary, long mirror) {
        if (primary == mirror) return false;
        var left = ReadBytes(handle, primary - 0x30, 0x30);
        var right = ReadBytes(handle, mirror, 0x60);
        long item = BitConverter.ToInt64(left, 0);
        long asset = BitConverter.ToInt64(left, 8);
        long name = BitConverter.ToInt64(left, 16);
        long owner = BitConverter.ToInt64(left, 0x28);
        return item > 0x10000 && asset > 0 && name > 0 && owner > 0x10000
            && item == BitConverter.ToInt64(right, 8)
            && asset == BitConverter.ToInt64(right, 0x10)
            && name == BitConverter.ToInt64(right, 0x18)
            && owner == BitConverter.ToInt64(right, 0x50);
    }

    static int ReadSlotQuantity(IntPtr handle, long address, ulong identity) {
        var data = ReadBytes(handle, address - 12, 28);
        var words = new int[7];
        Buffer.BlockCopy(data, 0, words, 0, data.Length);
        if (SlotContext(words, 3) != identity)
            throw new InvalidOperationException("The calibrated stack moved. Scan slot 1 again.");
        return words[3];
    }

    public static int FindSlot(int quantity) {
        if (quantity < 1 || quantity > 9999)
            throw new InvalidOperationException("Enter the current slot 1 quantity.");
        var games = System.Diagnostics.Process.GetProcessesByName("ZEROSievert2-Win64-Shipping");
        try {
            if (games.Length != 1) throw new InvalidOperationException("Open exactly one solo game.");
            var game = games[0];
            long started = game.StartTime.ToUniversalTime().Ticks;
            if (slotProcess != game.Id || slotStarted != started || slotAddress != 0) ResetSlot();
            if (slotQuantities != null && slotQuantities.Contains(quantity))
                throw new InvalidOperationException("Use a different quantity for each scan.");

            var handle = OpenProcess(0x410, false, game.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                var matches = new Dictionary<long, ulong>();
                var words = new int[262144];
                ulong next = 0;
                Region region;
                while (VirtualQueryEx(handle, next, out region, (UIntPtr)48) != UIntPtr.Zero && region.Size > 0) {
                    next = region.Base + region.Size;
                    if (region.State != 0x1000 || region.Type != 0x20000 || region.Protection != 4) continue;
                    for (ulong address = region.Base; address < next;) {
                        int bytes = (int)Math.Min((ulong)words.Length * 4, next - address);
                        UIntPtr read;
                        if (ReadWords(handle, address, words, (UIntPtr)bytes, out read)) {
                            int count = (int)(read.ToUInt64() / 4);
                            for (int i = 3; i + 3 < count; i++) {
                                if (words[i] != quantity) continue;
                                long candidate = (long)(address + (ulong)i * 4);
                                ulong previous = 0;
                                if (slotCandidates != null && !slotCandidates.TryGetValue(candidate, out previous)) continue;
                                ulong identity = SlotContext(words, i);
                                if (identity != 0 && (slotCandidates == null || identity == previous))
                                    matches[candidate] = identity;
                            }
                        }
                        address += (ulong)(address + (ulong)bytes < next ? bytes - 24 : bytes);
                    }
                }
                if (matches.Count == 0) {
                    ResetSlot();
                    throw new InvalidOperationException("No stable quantity record matched. Start again with a stack that stays in slot 1.");
                }
                slotProcess = game.Id;
                slotStarted = started;
                slotCandidates = matches;
                if (slotQuantities == null) slotQuantities = new HashSet<int>();
                slotQuantities.Add(quantity);
                if (slotQuantities.Count >= 2 && matches.Count <= 64) {
                    var pairs = new List<KeyValuePair<long, long>>();
                    foreach (long primary in matches.Keys) {
                        foreach (long mirror in matches.Keys) {
                            if (primary == mirror) continue;
                            try {
                                if (SlotPairMatches(handle, primary, mirror))
                                    pairs.Add(new KeyValuePair<long, long>(primary, mirror));
                            } catch (Win32Exception) { }
                        }
                    }
                    if (pairs.Count == 1) {
                        slotAddress = pairs[0].Key;
                        slotMirror = pairs[0].Value;
                        slotIdentity = matches[slotAddress];
                        slotMirrorIdentity = matches[slotMirror];
                        slotQuantity = quantity;
                        slotCandidates = null;
                        return 0;
                    }
                }
                return matches.Count;
            } finally { CloseHandle(handle); }
        } finally { foreach (var game in games) game.Dispose(); }
    }

    public static int SetSlot(int target) {
        if (slotAddress == 0 || target < 1 || target > 9999)
            throw new InvalidOperationException("Calibrate slot 1 and enter a quantity from 1 to 9,999.");
        using (var process = System.Diagnostics.Process.GetProcessById(slotProcess)) {
            if (process.StartTime.ToUniversalTime().Ticks != slotStarted)
                throw new InvalidOperationException("The game restarted. Scan slot 1 again.");
            var handle = OpenProcess(0x438, false, process.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                if (!SlotPairMatches(handle, slotAddress, slotMirror)
                    || ReadSlotQuantity(handle, slotAddress, slotIdentity) != slotQuantity
                    || ReadSlotQuantity(handle, slotMirror, slotMirrorIdentity) != slotQuantity)
                    throw new InvalidOperationException("The calibrated stack changed. Scan slot 1 again.");
                var requested = BitConverter.GetBytes(target);
                WriteWord(handle, slotAddress, requested);
                try { WriteWord(handle, slotMirror, requested); }
                catch {
                    if (BitConverter.ToInt32(ReadWord(handle, slotAddress), 0) == target)
                        WriteWord(handle, slotAddress, BitConverter.GetBytes(slotQuantity));
                    throw;
                }
                if (BitConverter.ToInt32(ReadWord(handle, slotAddress), 0) != target
                    || BitConverter.ToInt32(ReadWord(handle, slotMirror), 0) != target)
                    throw new InvalidOperationException("The game changed the quantity during readback. Rescan slot 1.");
                slotQuantity = target;
                return slotQuantity;
            } finally { CloseHandle(handle); }
        }
    }

    public static int FindMagazine() {
        magazineAddresses = null;
        var games = System.Diagnostics.Process.GetProcessesByName("ZEROSievert2-Win64-Shipping");
        try {
            if (games.Length != 1) throw new InvalidOperationException("Open exactly one solo game.");
            var game = games[0];
            var handle = OpenProcess(0x410, false, game.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                var inventory = new HashSet<long>();
                var equipped = new HashSet<long>();
                var attributes = new Dictionary<long, HashSet<long>>();
                var words = new int[262144];
                ulong next = 0;
                Region region;
                while (VirtualQueryEx(handle, next, out region, (UIntPtr)48) != UIntPtr.Zero && region.Size > 0) {
                    next = region.Base + region.Size;
                    if (region.State != 0x1000 || region.Type != 0x20000 || region.Protection != 4) continue;
                    for (ulong address = region.Base; address < next;) {
                        int bytes = (int)Math.Min((ulong)words.Length * 4, next - address);
                        UIntPtr read;
                        if (ReadWords(handle, address, words, (UIntPtr)bytes, out read)) {
                            int count = (int)(read.ToUInt64() / 4);
                            for (int i = 8; i + 8 < count; i++) {
                                if (i >= 54 && (i & 1) == 0 && words[i-53] >= 0x7000 && words[i-53] <= 0x7FFF
                                    && IsHeapHighWord(words[i-45]) && IsHeapHighWord(words[i+1])
                                    && words[i+2] >= 1 && words[i+2] <= 32 && words[i+3] >= words[i+2] && words[i+3] <= 64) {
                                    long outer = ((long)words[i-45] << 32) | (uint)words[i-46];
                                    HashSet<long> headers;
                                    if (!attributes.TryGetValue(outer, out headers))
                                        attributes[outer] = headers = new HashSet<long>();
                                    headers.Add((long)(address + (ulong)i * 4));
                                }
                                int loaded = words[i];
                                if (loaded < 0 || loaded > 255) continue;
                                long candidate = (long)(address + (ulong)i * 4);
                                int before = words[i-1], after = words[i+1];
                                if (before >= 1 && before <= 255 && loaded <= before && after == 0
                                    && words[i-2] == 0 && words[i+4] == 0 && words[i+5] == 0
                                    && IsHeapHighWord(words[i-3]) && IsHeapHighWord(words[i+3])) {
                                    long owner = ((long)words[i-3] << 32) | (uint)words[i-4];
                                    if (IsMagazineOwner(handle, owner)) inventory.Add(candidate);
                                } else if (after >= 1 && after <= 255 && loaded <= after && words[i-5] == 0
                                    && words[i-6] == 0x41800000 && words[i-7] == 0x42200000
                                    && IsHeapHighWord(words[i-1]) && IsHeapHighWord(words[i-3]) && IsHeapHighWord(words[i+3])) {
                                    equipped.Add(candidate);
                                }
                            }
                        }
                        address += (ulong)(address + (ulong)bytes < next ? bytes - 256 : bytes);
                    }
                }
                long[] match = null;
                int capacity = 0;
                foreach (long weapon in equipped) {
                    int rounds = BitConverter.ToInt32(ReadWord(handle, weapon), 0);
                    int size = BitConverter.ToInt32(ReadWord(handle, weapon + 4), 0);
                    foreach (long item in inventory) {
                        if (BitConverter.ToInt32(ReadWord(handle, item), 0) != rounds
                            || BitConverter.ToInt32(ReadWord(handle, item - 4), 0) != size) continue;
                        if (match != null) throw new InvalidOperationException("Several equipped magazine records matched. Waiting for a unique match.");
                        match = new[] { item, weapon };
                        capacity = size;
                    }
                }
                if (match == null) throw new InvalidOperationException("No equipped magazine matched. Equip a supported weapon.");
                magazineIdentity = ReadMagazineIdentity(handle, match);
                HashSet<long> candidates;
                if (!attributes.TryGetValue(magazineIdentity[0], out candidates))
                    throw new InvalidOperationException("No ammo attribute array is owned by the equipped item.");
                var linked = new List<long>();
                foreach (long header in candidates) {
                    try { ResolveAmmoAttribute(handle, header, magazineIdentity[0], capacity); linked.Add(header); }
                    catch (Win32Exception) { }
                    catch (InvalidOperationException) { }
                }
                if (linked.Count != 1)
                    throw new InvalidOperationException("The equipped item's ammo field did not resolve uniquely.");
                magazineAttributeHeader = linked[0];
                magazineAddresses = match;
                magazineProcess = game.Id;
                magazineStarted = game.StartTime.ToUniversalTime().Ticks;
                magazineCapacity = capacity;
                return capacity;
            } finally { CloseHandle(handle); }
        } finally { foreach (var game in games) game.Dispose(); }
    }

    public static System.Threading.Tasks.Task<int> FindMagazineAsync() {
        return System.Threading.Tasks.Task.Run((Func<int>)FindMagazine);
    }

    static long ResolveAmmoAttribute(IntPtr handle, long header, long owner, int capacity) {
        long outer = BitConverter.ToInt64(ReadBytes(handle, header - 0xB8, 8), 0);
        var descriptor = ReadBytes(handle, header, 16);
        long data = BitConverter.ToInt64(descriptor, 0);
        int count = BitConverter.ToInt32(descriptor, 8);
        int limit = BitConverter.ToInt32(descriptor, 12);
        if (outer != owner || data <= 0 || (data & 7) != 0 || count < 1 || count > 32 || limit < count || limit > 64)
            throw new InvalidOperationException("The equipped item's ammo array changed.");
        var entries = ReadBytes(handle, data, count * 0x48);
        long found = 0;
        for (int offset = 0; offset < entries.Length; offset += 0x48) {
            if (BitConverter.ToInt32(entries, offset) != 0x3E882 || BitConverter.ToInt32(entries, offset+4) != 0) continue;
            float value = BitConverter.ToSingle(entries, offset+12);
            if (found != 0 || !(value >= 0 && value <= capacity) || value != Math.Truncate(value))
                throw new InvalidOperationException("The equipped item's ammo value is invalid.");
            found = data + offset + 12;
        }
        if (found == 0) throw new InvalidOperationException("The equipped item's ammo value was not found.");
        return found;
    }

    static bool IsHeapHighWord(int value) { return value >= 0x100 && value <= 0x7FF; }

    static bool IsMagazineOwner(IntPtr handle, long address) {
        if (address <= 0 || (address & 7) != 0) return false;
        try {
            var owner = ReadBytes(handle, address, 0x60);
            if (BitConverter.ToInt64(owner, 0x58) != address) return false;
            long table = BitConverter.ToInt64(owner, 0);
            Region region;
            return table > 0 && VirtualQueryEx(handle, (ulong)table, out region, (UIntPtr)48) != UIntPtr.Zero
                && region.State == 0x1000 && region.Type == 0x1000000;
        } catch (Win32Exception) { return false; }
    }

    static long[] ReadMagazineIdentity(IntPtr handle, long[] addresses) {
        return new[] {
            BitConverter.ToInt64(ReadBytes(handle, addresses[0] - 16, 8), 0),
            BitConverter.ToInt64(ReadBytes(handle, addresses[0] + 8, 8), 0),
            BitConverter.ToInt64(ReadBytes(handle, addresses[1] - 8, 8), 0)
        };
    }

    public static int Magazine(bool refill) {
        if (magazineAddresses == null) throw new InvalidOperationException("Waiting to locate the equipped magazine.");
        using (var process = System.Diagnostics.Process.GetProcessById(magazineProcess)) {
            if (process.StartTime.ToUniversalTime().Ticks != magazineStarted)
                throw new InvalidOperationException("The game restarted.");
            var handle = OpenProcess(refill ? 0x438u : 0x410u, false, process.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                var identity = ReadMagazineIdentity(handle, magazineAddresses);
                for (int i = 0; i < identity.Length; i++)
                    if (identity[i] != magazineIdentity[i])
                        throw new InvalidOperationException("The equipped weapon changed.");
                long first = magazineAddresses[0], second = magazineAddresses[1];
                long attribute = ResolveAmmoAttribute(handle, magazineAttributeHeader, identity[0], magazineCapacity);
                int named = (int)Read(handle, attribute);
                int loaded = BitConverter.ToInt32(ReadWord(handle, first), 0);
                int other = BitConverter.ToInt32(ReadWord(handle, second), 0);
                if (BitConverter.ToInt32(ReadWord(handle, first - 4), 0) != magazineCapacity
                    || BitConverter.ToInt32(ReadWord(handle, second + 4), 0) != magazineCapacity
                    || loaded < 0 || loaded > magazineCapacity || other < 0 || other > magazineCapacity)
                    throw new InvalidOperationException("The magazine records changed.");
                if (!refill) return Math.Min(named, Math.Min(loaded, other));
                var capacity = BitConverter.GetBytes(magazineCapacity);
                if (named != magazineCapacity) Write(handle, attribute, magazineCapacity);
                if (loaded != magazineCapacity) WriteWord(handle, first, capacity);
                if (other != magazineCapacity) WriteWord(handle, second, capacity);
                return Math.Min((int)Read(handle, attribute), Math.Min(BitConverter.ToInt32(ReadWord(handle, first), 0),
                    BitConverter.ToInt32(ReadWord(handle, second), 0)));
            } finally { CloseHandle(handle); }
        }
    }
    static readonly int[] survivalNames = { 0x3FA18, 0x3FA36, 0x3FA54 };
    static readonly int[] survivalOffsets = { 0x54, 0x9C, 0x12C };

    static long ResolveStamina(IntPtr handle, long header) {
        var descriptor = ReadBytes(handle, header + 0x10, 16);
        long records = BitConverter.ToInt64(descriptor, 0);
        int count = BitConverter.ToInt32(descriptor, 8);
        int capacity = BitConverter.ToInt32(descriptor, 12);
        if (records <= 0 || (records & 7) != 0 || count < 17 || capacity < count || capacity > 128)
            throw new InvalidOperationException("The stamina array changed. Find Stats again.");
        var data = ReadBytes(handle, records, count * 0x48);
        long stamina = 0;
        for (int offset = 0; offset < data.Length; offset += 0x48) {
            if (BitConverter.ToInt32(data, offset) != 0x20DFBA || BitConverter.ToInt32(data, offset + 8) != 1) continue;
            float value = BitConverter.ToSingle(data, offset + 12);
            if (stamina != 0 || !(value >= 0 && value <= 100))
                throw new InvalidOperationException("The stamina record is ambiguous or outside its expected range.");
            stamina = records + offset + 12;
        }
        if (stamina == 0) throw new InvalidOperationException("The stamina record was not found. Find Stats again.");
        return stamina;
    }

    static long ResolveSurvivalArray(IntPtr handle, long header) {
        var descriptor = ReadBytes(handle, header, 16);
        long records = BitConverter.ToInt64(descriptor, 0);
        int count = BitConverter.ToInt32(descriptor, 8);
        int capacity = BitConverter.ToInt32(descriptor, 12);
        if (records <= 0 || (records & 7) != 0 || count != 27 || capacity < count || capacity > 128)
            throw new InvalidOperationException("The player stat array changed. Find Stats again.");

        var data = ReadBytes(handle, records, 0x130);
        for (int i = 0; i < survivalOffsets.Length; i++) {
            int offset = survivalOffsets[i];
            float value = BitConverter.ToSingle(data, offset);
            if (BitConverter.ToInt32(data, offset - 12) != survivalNames[i]
                || BitConverter.ToInt32(data, offset - 4) != 1 || !(value >= 0 && value <= 100))
                throw new InvalidOperationException("The player stat fields changed. Find Stats again.");
        }
        return records;
    }

    public static void AttachSurvival() {
        survivalBase = 0;
        var games = System.Diagnostics.Process.GetProcessesByName("ZEROSievert2-Win64-Shipping");
        try {
            if (games.Length != 1) throw new InvalidOperationException("Open exactly one solo game.");
            var game = games[0];
            var handle = OpenProcess(0x410, false, game.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                var matches = new HashSet<long>();
                var words = new int[262144];
                ulong next = 0;
                Region region;
                while (VirtualQueryEx(handle, next, out region, (UIntPtr)48) != UIntPtr.Zero && region.Size > 0) {
                    next = region.Base + region.Size;
                    if (region.State != 0x1000 || region.Type != 0x20000 || region.Protection != 4) continue;
                    for (ulong address = region.Base; address < next;) {
                        int bytes = (int)Math.Min((ulong)words.Length * 4, next - address);
                        UIntPtr read;
                        if (ReadWords(handle, address, words, (UIntPtr)bytes, out read)) {
                            int count = (int)(read.ToUInt64() / 4);
                            for (int i = 0; i + 3 < count; i += 2) {
                                if (words[i+2] != 27 || words[i+3] < 27 || words[i+3] > 128
                                    || words[i+1] <= 0 || words[i+1] > 0x7FFF || (words[i] & 7) != 0) continue;
                                long header = (long)(address + (ulong)i * 4);
                                try { ResolveSurvivalArray(handle, header); ResolveStamina(handle, header); matches.Add(header); }
                                catch (Win32Exception) { }
                                catch (InvalidOperationException) { }
                            }
                        }
                        address += (ulong)(address + (ulong)bytes < next ? bytes - 8 : bytes);
                    }
                }
                if (matches.Count != 1)
                    throw new InvalidOperationException("Could not uniquely locate the active player stat array.");
                foreach (long header in matches) survivalBase = header;
                survivalProcess = game.Id;
                survivalStartTicks = game.StartTime.ToUniversalTime().Ticks;
            } finally { CloseHandle(handle); }
        } finally { foreach (var game in games) game.Dispose(); }
    }

    public static void AttachHealth() {
        healthAddresses = null;
        healthStatHeader = 0;
        AttachSurvival();
        var games = System.Diagnostics.Process.GetProcessesByName("ZEROSievert2-Win64-Shipping");
        try {
            if (games.Length != 1) throw new InvalidOperationException("Open exactly one solo game.");
            var game = games[0];
            var handle = OpenProcess(0x410, false, game.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                var matches = new List<long>();
                var words = new int[262144];
                ulong next = 0;
                Region region;
                while (VirtualQueryEx(handle, next, out region, (UIntPtr)48) != UIntPtr.Zero && region.Size > 0) {
                    next = region.Base + region.Size;
                    if (region.State != 0x1000 || region.Type != 0x20000 || region.Protection != 4) continue;
                    for (ulong address = region.Base; address < next;) {
                        int bytes = (int)Math.Min((ulong)words.Length * 4, next - address);
                        UIntPtr read;
                        if (ReadWords(handle, address, words, (UIntPtr)bytes, out read)) {
                            int count = (int)(read.ToUInt64() / 4);
                            for (int i = 2; i + 14 < count; i++) {
                                if (words[i+2] != 0x42DC0000 || words[i+14] != words[i+2]
                                    || words[i] != words[i+12] || words[i+1] != words[i+13]
                                    || words[i+3] != 0x40C00000 || words[i+4] != 0x42800000) continue;
                                if (words[i] <= 0 || words[i] > words[i+1] || words[i+1] > words[i+2]) continue;
                                long candidate = (long)(address + (ulong)i * 4);
                                if (!matches.Contains(candidate)) matches.Add(candidate);
                            }
                        }
                        address += (ulong)(bytes == words.Length * 4 && address + (ulong)bytes < next ? bytes - 68 : bytes);
                    }
                }
                if (matches.Count < 1 || matches.Count > 8)
                    throw new InvalidOperationException("Could not isolate the active health records.");
                float hp = Read(handle, matches[0]);
                float cap = Read(handle, matches[0] + 4);
                foreach (long candidate in matches)
                    if (Read(handle, candidate) != hp || Read(handle, candidate + 4) != cap)
                        throw new InvalidOperationException("Health records disagree. Try again while in the inventory.");
                healthAddresses = matches.ToArray();
                healthProcess = game.Id;
                healthStartTicks = game.StartTime.ToUniversalTime().Ticks;
                if (survivalProcess != healthProcess || survivalStartTicks != healthStartTicks)
                    throw new InvalidOperationException("The game restarted during health discovery.");
                healthStatHeader = survivalBase;
            } finally { CloseHandle(handle); }
        } finally { foreach (var game in games) game.Dispose(); }
    }

    public static int AttachMoney(int balance) {
        moneyAddresses = null;
        if (balance < 1 || balance > 16000000)
            throw new InvalidOperationException("Enter the current in-game balance (1 to 16,000,000).");
        var games = System.Diagnostics.Process.GetProcessesByName("ZEROSievert2-Win64-Shipping");
        try {
            if (games.Length != 1) throw new InvalidOperationException("Open exactly one solo game.");
            var game = games[0];
            var handle = OpenProcess(0x410, false, game.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                var matches = new List<long>[5];
                for (int i = 0; i < matches.Length; i++) matches[i] = new List<long>();
                var words = new int[262144];
                int displayed = BitConverter.ToInt32(BitConverter.GetBytes((float)balance), 0);
                ulong next = 0;
                Region region;
                while (VirtualQueryEx(handle, next, out region, (UIntPtr)48) != UIntPtr.Zero && region.Size > 0) {
                    next = region.Base + region.Size;
                    if (region.State != 0x1000 || region.Type != 0x20000 || region.Protection != 4) continue;
                    for (ulong address = region.Base; address < next;) {
                        int bytes = (int)Math.Min((ulong)words.Length * 4, next - address);
                        UIntPtr read;
                        if (ReadWords(handle, address, words, (UIntPtr)bytes, out read)) {
                            int count = (int)(read.ToUInt64() / 4);
                            for (int i = 8; i + 8 < count; i++) {
                                int kind = -1;
                                if (words[i] == balance) {
                                    if (words[i-2] == 0x20DF88 && words[i-1] == 0 && words[i+1] == 0) kind = 0;
                                    else if (words[i-8] == 0 && words[i-7] == 0 && words[i-6] == 0
                                        && words[i-5] == 1 && words[i-1] == 0 && words[i+1] == 0x6E
                                        && words[i-2] >= 0x3FC00000 && words[i-2] < 0x40000000) kind = 1;
                                    else if (words[i-7] == 0x01010001 && words[i-1] == 0x00010101 && words[i+1] == 1) kind = 2;
                                    else {
                                        bool isolated = true;
                                        for (int j = i - 8; j <= i + 8; j++)
                                            if (j != i && words[j] != 0) { isolated = false; break; }
                                        if (isolated) kind = 3;
                                    }
                                } else if (words[i] == displayed && words[i-5] == 1 && words[i-3] == 0x20DF88 && words[i-2] == 0 && words[i-1] == 0) kind = 4;
                                if (kind >= 0) {
                                    long candidate = (long)(address + (ulong)i * 4);
                                    if (!matches[kind].Contains(candidate)) matches[kind].Add(candidate);
                                }
                            }
                        }
                        address += (ulong)(bytes == words.Length * 4 && address + (ulong)bytes < next ? bytes - 64 : bytes);
                    }
                }
                for (int i = 0; i < matches.Length; i++)
                    if (matches[i].Count != 1)
                        throw new InvalidOperationException("Could not uniquely locate all money records. Check the in-game balance.");
                long wallet = matches[0][0];
                long transaction = BitConverter.ToInt64(ReadBytes(handle, wallet + 0x18, 8), 0);
                if (transaction <= 0 || (transaction & 7) != 0 || BitConverter.ToInt32(ReadWord(handle, transaction + 0x1C), 0) != balance)
                    throw new InvalidOperationException("The linked transaction balance did not match.");
                moneyAddresses = new[] { wallet, matches[3][0], matches[1][0], matches[2][0], matches[4][0] };
                moneyProcess = game.Id;
                moneyStartTicks = game.StartTime.ToUniversalTime().Ticks;
                return balance;
            } finally { CloseHandle(handle); }
        } finally { foreach (var game in games) game.Dispose(); }
    }

    public static int PlayerBalance() {
        if (survivalBase == 0) AttachSurvival();
        int balance;
        using (var process = System.Diagnostics.Process.GetProcessById(survivalProcess)) {
            if (process.StartTime.ToUniversalTime().Ticks != survivalStartTicks)
                throw new InvalidOperationException("Refresh the player stats before locating money.");
            var handle = OpenProcess(0x410, false, process.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                long wallet = ResolveSurvivalArray(handle, survivalBase) + 13 * 0x48;
                float value = Read(handle, wallet + 12);
                if (BitConverter.ToInt32(ReadWord(handle, wallet), 0) != 0x20DF88
                    || !(value >= 1 && value <= 16000000) || value != Math.Truncate(value))
                    throw new InvalidOperationException("The named wallet record did not match.");
                balance = (int)value;
            } finally { CloseHandle(handle); }
        }
        return balance;
    }

    public static int SkillPoints(int? target) {
        if (target.HasValue && (target.Value < 0 || target.Value > 999))
            throw new InvalidOperationException("Enter a skill-point total from 0 to 999.");
        if (survivalBase == 0) AttachSurvival();
        using (var process = System.Diagnostics.Process.GetProcessById(survivalProcess)) {
            if (process.StartTime.ToUniversalTime().Ticks != survivalStartTicks)
                throw new InvalidOperationException("Refresh the player stats before setting skill points.");
            var handle = OpenProcess(target.HasValue ? 0x438u : 0x410u, false, process.Id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                long entry = ResolveSurvivalArray(handle, survivalBase) + 14 * 0x48;
                var field = ReadBytes(handle, entry, 16);
                float current = BitConverter.ToSingle(field, 12);
                if (BitConverter.ToInt32(field, 0) != 0x20DFA9 || BitConverter.ToInt32(field, 4) != 0
                    || !(current >= 0 && current <= 999) || current != Math.Truncate(current))
                    throw new InvalidOperationException("The named skill-point record did not match.");
                if (!target.HasValue || current == target.Value) return (int)current;
                Write(handle, entry + 12, target.Value);
                float actual = Read(handle, entry + 12);
                if (actual != target.Value)
                    throw new InvalidOperationException("The game changed the skill points during readback.");
                return (int)actual;
            } finally { CloseHandle(handle); }
        }
    }

    static float Read(IntPtr handle, long address) {
        return BitConverter.ToSingle(ReadWord(handle, address), 0);
    }

    static byte[] ReadBytes(IntPtr handle, long address, int length) {
        var data = new byte[length];
        IntPtr read;
        if (!ReadProcessMemory(handle, new IntPtr(address), data, new IntPtr(length), out read) || read.ToInt64() != length)
            throw new Win32Exception(Marshal.GetLastWin32Error());
        return data;
    }

    static byte[] ReadWord(IntPtr handle, long address) {
        return ReadBytes(handle, address, 4);
    }

    static void Write(IntPtr handle, long address, float value) {
        WriteWord(handle, address, BitConverter.GetBytes(value));
    }

    static void WriteWord(IntPtr handle, long address, byte[] data) {
        IntPtr written;
        if (!WriteProcessMemory(handle, new IntPtr(address), data, new IntPtr(4), out written) || written.ToInt64() != 4)
            throw new Win32Exception(Marshal.GetLastWin32Error());
    }

    public static int Money(int? target) {
        if (moneyAddresses == null)
            throw new InvalidOperationException("Enter the current balance and select Find Money.");
        int id = moneyProcess;
        long wallet = moneyAddresses[0];
        using (var process = System.Diagnostics.Process.GetProcessById(id)) {
            if (process.StartTime.ToUniversalTime().Ticks != moneyStartTicks)
                throw new InvalidOperationException("The game restarted. Find Money again.");
            var handle = OpenProcess(target.HasValue ? 0x438u : 0x410u, false, id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                long transaction = BitConverter.ToInt64(ReadBytes(handle, wallet + 0x18, 8), 0);
                if (transaction <= 0 || (transaction & 7) != 0)
                    throw new InvalidOperationException("The money transaction reference is no longer valid.");
                long[] addresses = {
                    wallet, moneyAddresses[1], moneyAddresses[2],
                    transaction + 0x1C, moneyAddresses[3], moneyAddresses[4]
                };
                var original = new byte[addresses.Length][];
                for (int i = 0; i < addresses.Length; i++) original[i] = ReadWord(handle, addresses[i]);
                int balance = BitConverter.ToInt32(original[0], 0);
                for (int i = 0; i < addresses.Length - 1; i++)
                    if (BitConverter.ToInt32(original[i], 0) != balance)
                        throw new InvalidOperationException("Money records disagree. Refresh after the transaction settles.");
                float displayed = BitConverter.ToSingle(original[addresses.Length - 1], 0);
                if (!(balance >= 0 && balance <= 16000000 && displayed >= 0 && displayed <= 16000000))
                    throw new InvalidOperationException("Money records no longer match this session.");
                if (!target.HasValue || (balance == target.Value && displayed == target.Value)) return balance;
                var integer = BitConverter.GetBytes(target.Value);
                var floating = BitConverter.GetBytes((float)target.Value);
                int completed = 0;
                try {
                    for (; completed < addresses.Length; completed++)
                        WriteWord(handle, addresses[completed], completed == addresses.Length - 1 ? floating : integer);
                } catch {
                    for (int i = completed - 1; i >= 0; i--) {
                        int written = BitConverter.ToInt32(i == addresses.Length - 1 ? floating : integer, 0);
                        if (BitConverter.ToInt32(ReadWord(handle, addresses[i]), 0) == written)
                            WriteWord(handle, addresses[i], original[i]);
                    }
                    throw;
                }
                return BitConverter.ToInt32(ReadWord(handle, addresses[0]), 0);
            } finally { CloseHandle(handle); }
        }
    }

    public static float[] Survival(float? target) {
        if (survivalBase == 0) throw new InvalidOperationException("Select Find Stats.");
        int id = survivalProcess;
        using (var process = System.Diagnostics.Process.GetProcessById(id)) {
            if (process.StartTime.ToUniversalTime().Ticks != survivalStartTicks)
                throw new InvalidOperationException("The game restarted. Find Stats again.");
            var handle = OpenProcess(target.HasValue ? 0x438u : 0x410u, false, id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                long records = ResolveSurvivalArray(handle, survivalBase);
                long stamina = ResolveStamina(handle, survivalBase);
                long[] addresses = { records + survivalOffsets[2], records + survivalOffsets[0], records + survivalOffsets[1], stamina };
                var values = new float[addresses.Length];
                for (int i = 0; i < addresses.Length; i++) values[i] = Read(handle, addresses[i]);
                if (target.HasValue) {
                    for (int i = 0; i < addresses.Length; i++) {
                        long address = addresses[i];
                        if (values[i] != target.Value) Write(handle, address, target.Value);
                        values[i] = Read(handle, address);
                    }
                }
                return values;
            } finally { CloseHandle(handle); }
        }
    }

    public static float[] Access(float? target, bool heal) {
        if (healthAddresses == null || healthStatHeader == 0)
            throw new InvalidOperationException("Select Find Health.");
        int id = healthProcess;
        using (var process = System.Diagnostics.Process.GetProcessById(id)) {
            if (process.StartTime.ToUniversalTime().Ticks != healthStartTicks)
                throw new InvalidOperationException("The game restarted. Find Health again.");
            var handle = OpenProcess(target.HasValue || heal ? 0x438u : 0x410u, false, id);
            if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                long recordBase = ResolveSurvivalArray(handle, healthStatHeader);
                long namedHealthAddress = recordBase + 12;
                float namedHealth = Read(handle, namedHealthAddress);
                if (BitConverter.ToInt32(ReadWord(handle, recordBase), 0) != 0x3F9FA || !(namedHealth > 0 && namedHealth <= 110))
                    throw new InvalidOperationException("The player-health record changed. Find Health again.");
                float currentCap = 110;
                foreach (long address in healthAddresses) {
                    float current = Read(handle, address);
                    float cap = Read(handle, address + 4);
                    if (!(Read(handle, address + 8) == 110 && Read(handle, address + 0x38) == 110
                        && cap > 0 && cap <= 110 && current >= 0 && current <= cap))
                        throw new InvalidOperationException("Health records changed. Find Health again.");
                    currentCap = Math.Min(currentCap, cap);
                }
                if (target.HasValue || heal) {
                    float value = heal ? currentCap : Math.Min(currentCap, target.Value);
                    if (namedHealth != value) Write(handle, namedHealthAddress, value);
                    foreach (long address in healthAddresses)
                        if (Read(handle, address) != value) Write(handle, address, value);
                    namedHealth = Read(handle, namedHealthAddress);
                }
                return new[] { namedHealth, currentCap };
            } finally { CloseHandle(handle); }
        }
    }
}
'@

if ($ReadMoney) {
    $null = [Zs2Health]::AttachMoney($CurrentBalance)
    'Money: {0:N0}' -f [Zs2Health]::Money($null)
    exit
}
if ($ReadStats) {
    [Zs2Health]::AttachSurvival()
    $stats = [Zs2Health]::Survival($null)
    'Energy {0:0.##} | Hunger {1:0.##} | Thirst {2:0.##} | Stamina {3:0.##}' -f $stats[0], $stats[1], $stats[2], $stats[3]
    exit
}
if ($ReadHealth) {
    [Zs2Health]::AttachHealth()
    $health = [Zs2Health]::Access($null, $false)
    'Health: {0} / {1} HP.' -f $health[0], $health[1]
    exit
}
if ($FullHeal) {
    [Zs2Health]::AttachHealth()
    $before = [Zs2Health]::Access($null, $false)
    $after = [Zs2Health]::Access($null, $true)
    "Health before: $($before -join '/'); after: $($after -join '/')"
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

$form = New-Object Windows.Forms.Form
$form.Text = 'ZS2 Cheat GUI'
$form.ClientSize = New-Object Drawing.Size(680, 808)
$form.MinimumSize = New-Object Drawing.Size(696, 500)
$form.AutoScroll = $true
$form.StartPosition = 'CenterScreen'
$form.AutoScaleMode = 'Dpi'
$form.Font = New-Object Drawing.Font('Segoe UI', 10)
$form.Add_HandleCreated({ [Zs2Health]::SetDarkTitleBar($form.Handle) })

function Get-Color([string]$hex) { [Drawing.ColorTranslator]::FromHtml($hex) }
$canvas = Get-Color '#11161B'
$surface = Get-Color '#1A2229'
$inputBackground = Get-Color '#11191F'
$border = Get-Color '#3A4C56'
$ink = Get-Color '#EAF2F5'
$muted = Get-Color '#A8BBC5'
$accent = Get-Color '#76E1C1'
$form.BackColor = $canvas
$form.ForeColor = $ink

function Add-Control($parent, $type, $label, $x, $y, $width, $height) {
    $control = New-Object "Windows.Forms.$type"
    $control.Text = $label
    $control.SetBounds($x, $y, $width, $height)
    $control.ForeColor = $ink
    $control.BackColor = $parent.BackColor
    switch ($type) {
        'Panel' { $control.BackColor = $surface }
        'Button' {
            $control.UseVisualStyleBackColor = $false
            $control.FlatStyle = 'Flat'
            $control.FlatAppearance.BorderColor = $border
            $control.FlatAppearance.MouseOverBackColor = Get-Color '#263942'
            $control.FlatAppearance.MouseDownBackColor = Get-Color '#304852'
        }
        'NumericUpDown' {
            $control.BackColor = $inputBackground
            $control.BorderStyle = 'FixedSingle'
            $control.TextAlign = 'Left'
            $control.Font = New-Object Drawing.Font('Segoe UI', 12)
            foreach ($child in $control.Controls) {
                if ($child.GetType().Name -eq 'UpDownButtons') { $child.Hide() }
            }
        }
        'CheckBox' { $control.FlatStyle = 'Flat' }
    }
    $parent.Controls.Add($control)
    $control
}

function Add-Label($parent, $text, $x, $y, $width, $height, $style) {
    $label = Add-Control $parent Label $text $x $y $width $height
    switch ($style) {
        'title'   { $label.Font = New-Object Drawing.Font('Segoe UI Semibold', 21) }
        'section' { $label.Font = New-Object Drawing.Font('Segoe UI Semibold', 12) }
        'status'  { $label.ForeColor = $muted }
        'value'   { $label.Font = New-Object Drawing.Font('Segoe UI Semibold', 19); $label.ForeColor = $accent }
        'caption' { $label.ForeColor = $muted; $label.Font = New-Object Drawing.Font('Segoe UI', 9) }
    }
    $label
}

$null = Add-Label $form 'ZERO Sievert 2' 24 16 335 43 title
$chessButton = Add-Control $form Button 'Chess' 540 22 116 34

function Show-Chess {
    $chess = New-Object Windows.Forms.Form
    $chess.Text = 'Bartender Chess'
    $chess.ClientSize = New-Object Drawing.Size(456, 514)
    $chess.StartPosition = 'CenterParent'
    $chess.FormBorderStyle = 'FixedDialog'
    $chess.MaximizeBox = $false
    $chess.BackColor = $canvas
    $chess.ForeColor = $ink
    $chess.Font = $form.Font
    $chess.Add_HandleCreated({ [Zs2Health]::SetDarkTitleBar($chess.Handle) })
    $state = @{
        Position = $null
        Fen = ''
        Best = ''
        Scan = $null
        Attached = $false
        RetryAt = [DateTime]::MinValue
    }
    $squares = @{}
    $glyphs = @{ 80='♙';78='♘';66='♗';82='♖';81='♕';75='♔';112='♟';110='♞';98='♝';114='♜';113='♛';107='♚' }
    $light = Get-Color '#ABC6BA'
    $dark = Get-Color '#567E74'
    $sourceColor = Get-Color '#E8C75A'
    $targetColor = Get-Color '#83DFA7'
    $detail = Add-Label $chess 'Waiting for live match' 20 14 280 36 section
    $turnStatus = Add-Label $chess "Open the bartender's chess table in-game." 20 464 413 38 status
    $top = Add-Control $chess CheckBox 'Stay on top' 305 14 125 31
    $top.Add_CheckedChanged({ $chess.TopMost = $top.Checked })

    for ($row=0; $row -lt 8; $row++) {
        $null = Add-Label $chess ([string]($row+1)) 15 (68+46*$row) 20 20 caption
        for ($column=0; $column -lt 8; $column++) {
            $file = 'hgfedcba'[$column]
            $square = "$file$($row+1)"
            $cell = Add-Control $chess Label '' (33+46*$column) (55+46*$row) 46 46
            $cell.TextAlign = 'MiddleCenter'
            $cell.Font = New-Object Drawing.Font('Segoe UI Symbol', 22)
            $cell.AccessibleName = $square
            $cell.Tag = if (($row+$column)%2) { $dark } else { $light }
            $cell.BackColor = $cell.Tag
            $squares[$square] = $cell
        }
    }
    for ($column=0; $column -lt 8; $column++) {
        $null = Add-Label $chess ([string]'hgfedcba'[$column]) (48+46*$column) 424 24 20 caption
    }

    function Update-ChessBoard {
        $detail.Text = if ($null -eq $state.Position) { 'Waiting for live match' }
            elseif ($state.Position.White) { "Bartender's move (White)" }
            else { 'Your move (Black)' }
        if ($state.Best) {
            $detail.Text += "  ·  $($state.Best.Substring(0,2)) → $($state.Best.Substring(2,2))"
        }
        foreach ($key in $squares.Keys) {
            $cell = $squares[$key]
            $piece = if ($null -ne $state.Position) { [int]$state.Position.Piece($key) } else { 0 }
            $cell.Text = $glyphs[$piece]
            $cell.ForeColor = if ($piece -ge 97) { [Drawing.Color]::FromArgb(26,39,38) } else { [Drawing.Color]::FromArgb(251,249,231) }
            $cell.BackColor = if ($state.Best -and $state.Best.StartsWith($key)) { $sourceColor }
                elseif ($state.Best -and $state.Best.Substring(2,2) -eq $key) { $targetColor }
                else { $cell.Tag }
        }
    }

    $chessTimer = New-Object Windows.Forms.Timer
    $chessTimer.Interval = 250
    $chessTimer.Add_Tick({
        try {
            if ($state.Attached) {
                $fen = [Zs2Health]::LiveChessPosition()
            } else {
                if ([DateTime]::UtcNow -lt $state.RetryAt) { return }
                if ($null -eq $state.Scan) {
                    $state.Scan = [Zs2Health]::FindChessFeedAsync()
                    return
                }
                if (!$state.Scan.IsCompleted) { return }
                $scan = $state.Scan
                $state.Scan = $null
                $fen = $scan.GetAwaiter().GetResult()
                $state.Attached = $true
            }
            if ($fen -eq $state.Fen) { return }
            $state.Position = [Zs2Chess]::new($fen)
            $state.Fen = $fen
            $state.Best = if (!$state.Position.White) { $state.Position.Best() } else { '' }
            $turnStatus.Text = if ($state.Best) { 'Live board · Highlighted squares show your suggested move.' }
                elseif ($state.Position.White) { 'Live board · Waiting for White to move.' }
                else { 'Live board · Black has no legal move.' }
            Update-ChessBoard
        } catch {
            $state.Attached = $false
            $state.RetryAt = [DateTime]::UtcNow.AddSeconds(3)
            $state.Position = $null
            $state.Fen = ''
            $state.Best = ''
            $turnStatus.Text = $_.Exception.GetBaseException().Message
            Update-ChessBoard
        }
    })
    $chess.Add_Shown({ $chessTimer.Start() })
    try { [void]$chess.ShowDialog($form) } finally { $chessTimer.Dispose(); $chess.Dispose() }
}
$chessButton.Add_Click({ Show-Chess })

$healthCard = Add-Control $form Panel '' 24 74 308 180
$null = Add-Label $healthCard 'Health' 16 12 140 26 section
$findHealth = Add-Control $healthCard Button 'Find Health' 184 13 108 30
$reading = Add-Label $healthCard '— / — HP' 16 49 276 38 value
$target = Add-Control $healthCard NumericUpDown '' 16 94 68 30
$target.Minimum = 1
$target.Maximum = 110
$target.Value = 87
$set = Add-Control $healthCard Button 'Set' 94 93 47 31
$heal = Add-Control $healthCard Button 'Full Heal' 150 93 82 31
$lock = Add-Control $healthCard CheckBox 'Lock' 241 94 61 30
$status = Add-Label $healthCard '' 16 132 276 40 status

$moneyCard = Add-Control $form Panel '' 348 74 308 180
$moneyReading = Add-Label $moneyCard 'Money' 16 11 276 25 section
$findMoney = Add-Control $moneyCard Button 'Refresh' 194 12 98 30
$moneyReading.Width = 174
$moneyTarget = Add-Control $moneyCard NumericUpDown '' 16 94 112 30
$moneyTarget.Maximum = 16000000
$moneyTarget.ThousandsSeparator = $true
$moneyTarget.Value = 1000000
$moneySet = Add-Control $moneyCard Button 'Set' 138 93 70 31
$moneyLock = Add-Control $moneyCard CheckBox 'Lock' 226 94 65 30
$moneySet.Enabled = $false
$moneyLock.Enabled = $false
$moneyStatus = Add-Label $moneyCard '' 16 132 276 40 status

$survivalCard = Add-Control $form Panel '' 24 270 632 166
$null = Add-Label $survivalCard 'Survival' 16 12 205 27 section
$survivalReading = Add-Label $survivalCard 'Energy, hunger, thirst, and stamina' 16 49 588 24 status
$findSurvival = Add-Control $survivalCard Button 'Find Stats' 486 13 130 31
$survivalTarget = Add-Control $survivalCard NumericUpDown '' 16 81 88 30
$survivalTarget.Maximum = 100
$survivalTarget.Value = 100
$survivalSet = Add-Control $survivalCard Button 'Set All' 118 80 88 31
$survivalLock = Add-Control $survivalCard CheckBox 'Lock All' 220 81 101 30
$survivalSet.Enabled = $false
$survivalLock.Enabled = $false
$survivalStatus = Add-Label $survivalCard '' 16 123 600 27 status
$ammoCard = Add-Control $form Panel '' 24 452 632 150
$null = Add-Label $ammoCard 'Magazine' 16 12 130 26 section
$magazineReading = Add-Label $ammoCard '— / — loaded' 16 48 245 35 value
$findMagazine = Add-Control $ammoCard Button 'Refresh' 494 13 122 30
$noReload = Add-Control $ammoCard CheckBox 'No Reload' 16 91 115 30
$ammoStatus = Add-Label $ammoCard '' 143 90 470 46 status
$slotCard = Add-Control $form Panel '' 24 618 632 166
$null = Add-Label $slotCard 'Backpack slot 1' 16 12 260 29 section
$null = Add-Label $slotCard 'Current quantity' 17 45 115 19 caption
$null = Add-Label $slotCard 'New quantity' 332 45 112 19 caption
$slotCurrent = Add-Control $slotCard NumericUpDown '' 16 67 96 28
$slotCurrent.Maximum = 9999
$slotCurrent.Minimum = 1
$slotScan = Add-Control $slotCard Button 'Scan Slot 1' 124 65 112 32
$slotReset = Add-Control $slotCard Button 'Reset' 246 65 68 32
$slotTarget = Add-Control $slotCard NumericUpDown '' 331 67 96 28
$slotTarget.Maximum = 9999
$slotTarget.Minimum = 1
$slotSet = Add-Control $slotCard Button 'Set Quantity' 439 65 130 32
$slotSet.Enabled = $false
$slotStatus = Add-Label $slotCard 'Enter the quantity of a stack in backpack slot 1.' 16 110 600 45 status
$skillsCard = Add-Control $form Panel '' 24 800 632 134
$null = Add-Label $skillsCard 'Skill Points' 16 12 190 28 section
$skillsReading = Add-Label $skillsCard '— unspent' 16 48 209 36 value
$skillsTarget = Add-Control $skillsCard NumericUpDown '' 230 50 95 29
$skillsTarget.Maximum = 999
$skillsTarget.Value = 5
$skillsSet = Add-Control $skillsCard Button 'Set Points' 339 48 102 32
$skillsSet.Enabled = $false
$skillsStatus = Add-Label $skillsCard '' 16 91 600 34 status
$form.AutoScrollMinSize = New-Object Drawing.Size(0, 958)
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 300
$healthTimer = New-Object Windows.Forms.Timer
$healthTimer.Interval = 50
$script:healthRetryAt = [DateTime]::MinValue
$script:healthNeedsAttach = $false
$ammoTimer = New-Object Windows.Forms.Timer
$ammoTimer.Interval = 50
$script:magazineRetryAt = [DateTime]::MinValue
$script:magazineNeedsAttach = $true
$script:activeMagazineCapacity = 0
$script:magazineDiscovery = $null

$slotScan.Add_Click({
    $slotSet.Enabled = $false
    $slotStatus.Text = 'Scanning slot 1 quantity…'
    $slotStatus.Refresh()
    try {
        $matches = [Zs2Health]::FindSlot([int]$slotCurrent.Value)
        if ($matches -eq 0) {
            $slotSet.Enabled = $true
            $slotStatus.Text = 'Linked quantity records found. Enter the desired quantity and select Set Quantity.'
        } else {
            $slotStatus.Text = 'Split or add a few units while leaving the same stack in slot 1. Enter its new quantity, then scan again.'
        }
    } catch { $slotStatus.Text = $_.Exception.GetBaseException().Message }
})
$slotReset.Add_Click({
    [Zs2Health]::ResetSlot()
    $slotSet.Enabled = $false
    $slotStatus.Text = 'Enter the quantity of a stack in backpack slot 1.'
})
$slotSet.Add_Click({
    try {
        $quantity = [Zs2Health]::SetSlot([int]$slotTarget.Value)
        $slotCurrent.Value = [decimal]$quantity
        $slotStatus.Text = "Quantity memory reads $quantity. Check the stack in your inventory."
    } catch {
        $slotSet.Enabled = $false
        $slotStatus.Text = $_.Exception.GetBaseException().Message
    }
})

function Update-Magazine([bool]$refill) {
    if ([DateTime]::UtcNow -lt $script:magazineRetryAt) { return }
    try {
        if ($script:magazineNeedsAttach) {
            if ($null -eq $script:magazineDiscovery) {
                $ammoStatus.Text = 'Locating the equipped magazine…'
                $script:magazineDiscovery = [Zs2Health]::FindMagazineAsync()
                return
            }
            if (!$script:magazineDiscovery.IsCompleted) { return }
            $completed = $script:magazineDiscovery
            $script:magazineDiscovery = $null
            $script:activeMagazineCapacity = $completed.GetAwaiter().GetResult()
            $script:magazineNeedsAttach = $false
        }
        $loaded = [Zs2Health]::Magazine($refill)
        $magazineReading.Text = '{0} / {1} loaded' -f $loaded, $script:activeMagazineCapacity
        $ammoStatus.Text = if ($refill -and $loaded -eq $script:activeMagazineCapacity) { 'No Reload active' }
                          elseif ($refill) { 'Refilling…' }
                          else { '' }
    } catch {
        $message = $_.Exception.GetBaseException().Message
        $script:magazineRetryAt = [DateTime]::UtcNow.AddSeconds(3)
        $script:magazineNeedsAttach = $true
        $magazineReading.Text = '— / — loaded'
        $ammoStatus.Text = if ($refill) { "No Reload waiting. $message" } else { $message }
    }
}

$findMagazine.Add_Click({
    $script:magazineNeedsAttach = $true
    $script:magazineRetryAt = [DateTime]::MinValue
    Update-Magazine $noReload.Checked
})
$noReload.Add_CheckedChanged({
    if ($noReload.Checked) {
        $script:magazineRetryAt = [DateTime]::MinValue
        Update-Magazine $true
        if ($noReload.Checked) { $ammoTimer.Start() }
    } else { $ammoTimer.Stop() }
})
$ammoTimer.Add_Tick({ Update-Magazine $true })

function Update-Health([bool]$write, [bool]$full) {
    try {
        if ($lock.Checked -and $script:healthNeedsAttach) {
            if ([DateTime]::UtcNow -lt $script:healthRetryAt) { return }
            [Zs2Health]::AttachHealth()
            $script:healthNeedsAttach = $false
        }
        $value = $null
        if ($write) { $value = [single]$target.Value }
        $health = [Zs2Health]::Access($value, $full)
        $reading.Text = '{0:0.##} / {1:0.##} HP' -f $health[0], $health[1]
        if ($full) { $target.Value = [decimal]$health[1] }
        if ($lock.Checked) {
            $status.Text = 'Health lock active'
            $form.Text = 'ZS2 Cheat GUI | Health Locked'
        } else {
            $status.Text = ''
            $form.Text = 'ZS2 Cheat GUI'
        }
    } catch {
        if ($lock.Checked) {
            $script:healthNeedsAttach = $true
            $script:healthRetryAt = [DateTime]::UtcNow.AddSeconds(2)
            $reading.Text = '— / — HP'
            $form.Text = 'ZS2 Cheat GUI | Health Lock Waiting'
            $status.Text = "Waiting for player health. Retrying…"
        } else {
            $form.Text = 'ZS2 Cheat GUI'
            $status.Text = $_.Exception.GetBaseException().Message
        }
    }
}

function Update-Survival([bool]$write) {
    try {
        $value = $null
        if ($write) { $value = [single]$survivalTarget.Value }
        $stats = [Zs2Health]::Survival($value)
        $survivalReading.Text = 'Energy {0:0.##}   Hunger {1:0.##}   Thirst {2:0.##}   Stamina {3:0.##}' -f $stats[0], $stats[1], $stats[2], $stats[3]
        $survivalStatus.Text = if ($survivalLock.Checked) { 'Survival lock active' } else { '' }
    } catch {
        $survivalLock.Checked = $false
        $survivalStatus.Text = $_.Exception.GetBaseException().Message
    }
}

function Update-SkillPoints([bool]$write) {
    try {
        $value = if ($write) { [int]$skillsTarget.Value }
        $points = [Zs2Health]::SkillPoints($value)
        $skillsReading.Text = '{0} unspent' -f $points
        $skillsSet.Enabled = $true
        $skillsStatus.Text = if ($write) { 'Point total set. Check the in-game skill tree.' } else { '' }
    } catch {
        $skillsSet.Enabled = $false
        $skillsStatus.Text = $_.Exception.GetBaseException().Message
    }
}

function Update-Money([bool]$write) {
    try {
        $value = $null
        if ($write) { $value = [int]$moneyTarget.Value }
        $balance = [Zs2Health]::Money($value)
        $moneyReading.Text = 'Money  {0:N0}' -f $balance
        $moneyStatus.Text = if ($moneyLock.Checked) { 'Money lock active' } else { '' }
    } catch {
        $message = $_.Exception.GetBaseException().Message
        if ($message -notlike 'Money records disagree.*') {
            $moneyLock.Checked = $false
        }
        $moneyStatus.Text = $message
    }
}

function Connect-Money {
    $moneySet.Enabled = $false
    $moneyLock.Enabled = $false
    $moneyStatus.Text = 'Locating the player wallet…'
    $moneyStatus.Refresh()
    try {
        $balance = [Zs2Health]::PlayerBalance()
        $moneyReading.Text = 'Money  {0:N0}' -f $balance
        $null = [Zs2Health]::AttachMoney($balance)
        $moneySet.Enabled = $true
        $moneyLock.Enabled = $true
        Update-Money $false
    } catch {
        $moneyStatus.Text = $_.Exception.GetBaseException().Message
    }
}

$set.Add_Click({ Update-Health $true $false })
$heal.Add_Click({ Update-Health $false $true })
$findHealth.Add_Click({
    try {
        [Zs2Health]::AttachHealth()
        $script:healthNeedsAttach = $false
        Update-Health $lock.Checked $false
    } catch { $status.Text = $_.Exception.GetBaseException().Message }
})
$lock.Add_CheckedChanged({
    if ($lock.Checked) {
        $script:healthRetryAt = [DateTime]::MinValue
        Update-Health $true $false
        $healthTimer.Start()
    } else {
        $healthTimer.Stop()
        $script:healthNeedsAttach = $false
        Update-Health $false $false
    }
})
$healthTimer.Add_Tick({ Update-Health $true $false })
$survivalSet.Add_Click({ Update-Survival $true })
$survivalLock.Add_CheckedChanged({ if ($survivalLock.Checked) { Update-Survival $true } })
$findSurvival.Add_Click({
    $survivalLock.Checked = $false
    $survivalSet.Enabled = $false
    $survivalLock.Enabled = $false
    $survivalStatus.Text = 'Finding survival records…'
    $survivalStatus.Refresh()
    try {
        [Zs2Health]::AttachSurvival()
        $survivalSet.Enabled = $true
        $survivalLock.Enabled = $true
        Update-Survival $false
        Update-SkillPoints $false
    } catch { $survivalStatus.Text = $_.Exception.GetBaseException().Message }
})
$moneySet.Add_Click({ Update-Money $true })
$skillsSet.Add_Click({ Update-SkillPoints $true })
$moneyLock.Add_CheckedChanged({ if ($moneyLock.Checked) { Update-Money $true } })
$findMoney.Add_Click({ $moneyLock.Checked = $false; Connect-Money })
$timer.Add_Tick({
    if (!$lock.Checked) { Update-Health $false $false }
    if (!$noReload.Checked) { Update-Magazine $false }
    if ($survivalSet.Enabled) { Update-Survival $survivalLock.Checked }
    if ($moneySet.Enabled) { Update-Money $moneyLock.Checked }
})
$form.Add_Shown({
    try { [Zs2Health]::AttachHealth() } catch {
        $status.Text = $_.Exception.GetBaseException().Message
    }
    if ($LockHealth) {
        $target.Value = $target.Maximum
        $lock.Checked = $true
    } else {
        Update-Health $false $false
    }
    try {
        Update-Survival $false
        if (!$survivalStatus.Text) {
            $survivalSet.Enabled = $true
            $survivalLock.Enabled = $true
        }
    } catch { $survivalStatus.Text = $_.Exception.GetBaseException().Message }
    Connect-Money
    Update-SkillPoints $false
    Update-Magazine $false
    $timer.Start()
})
try { [void]$form.ShowDialog() } finally { $ammoTimer.Dispose(); $healthTimer.Dispose(); $timer.Dispose(); $form.Dispose() }
