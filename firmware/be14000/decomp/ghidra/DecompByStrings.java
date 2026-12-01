// Decompile every function that references one of the marker strings.
// Markers are read from /tmp/ghidra_markers.txt (one per line).
// Output is written to /tmp/ghidra_decomp.txt
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Data;
import ghidra.program.model.listing.Function;
import ghidra.program.model.symbol.Reference;
import ghidra.program.model.symbol.ReferenceIterator;
import java.io.BufferedReader;
import java.io.FileReader;
import java.io.FileWriter;
import java.io.PrintWriter;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

public class DecompByStrings extends GhidraScript {

    @Override
    public void run() throws Exception {
        List<String> markers = new ArrayList<String>();
        BufferedReader br = new BufferedReader(new FileReader("/tmp/ghidra_markers.txt"));
        String line;
        while ((line = br.readLine()) != null) {
            line = line.trim();
            if (line.length() > 0) {
                markers.add(line);
            }
        }
        br.close();

        PrintWriter out = new PrintWriter(new FileWriter("/tmp/ghidra_decomp.txt"));
        out.println("PROGRAM: " + currentProgram.getName());
        out.println("MARKERS: " + markers);

        DecompInterface ifc = new DecompInterface();
        ifc.toggleCCode(true);
        ifc.toggleSyntaxTree(false);
        ifc.openProgram(currentProgram);

        Set<Long> done = new LinkedHashSet<Long>();
        int hits = 0;

        for (Data d : currentProgram.getListing().getDefinedData(true)) {
            if (!d.hasStringValue()) {
                continue;
            }
            String s = d.getValue().toString();
            boolean match = false;
            for (String m : markers) {
                if (s.contains(m)) {
                    match = true;
                    break;
                }
            }
            if (!match) {
                continue;
            }
            hits++;
            out.println("\n===== STRING " + d.getAddress() + " : " + s);
            ReferenceIterator it = currentProgram.getReferenceManager().getReferencesTo(d.getAddress());
            while (it.hasNext()) {
                Reference r = it.next();
                Address from = r.getFromAddress();
                Function f = getFunctionContaining(from);
                if (f == null) {
                    out.println("  (no function) ref " + from);
                    continue;
                }
                long key = f.getEntryPoint().getOffset();
                if (done.contains(key)) {
                    out.println("  -> already dumped " + f.getName());
                    continue;
                }
                done.add(key);
                out.println("\n----- FUNCTION " + f.getName() + " @" + f.getEntryPoint()
                        + "  (refers to: " + s + ")");
                DecompileResults res = ifc.decompileFunction(f, 60, monitor);
                if (res != null && res.decompileCompleted()) {
                    out.println(res.getDecompiledFunction().getC());
                } else {
                    out.println("  [decompile failed]");
                }
            }
        }
        out.println("\n\nMARKER STRINGS MATCHED: " + hits + "   FUNCTIONS DUMPED: " + done.size());
        out.close();
        println("DecompByStrings: strings=" + hits + " functions=" + done.size());
    }
}