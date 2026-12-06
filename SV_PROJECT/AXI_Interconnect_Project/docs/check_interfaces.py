"""Source-text audit only. Does not compile, elaborate or simulate SystemVerilog."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1]
expected = {
    'ACLK':1,'ARESETn':1,
    'AWID':4,'AWADDR':32,'AWLEN':4,'AWBURST':2,'AWLOCK':2,'AWCACHE':4,'AWPROT':3,'AWVALID':1,'AWREADY':1,
    'WDATA':32,'WSTRB':4,'WLAST':1,'WVALID':1,'WREADY':1,
    'BID':4,'BRESP':2,'BVALID':1,'BREADY':1,
    'ARID':4,'ARADDR':32,'ARLEN':4,'ARBURST':2,'ARLOCK':2,'ARCACHE':4,'ARPROT':3,'ARVALID':1,'ARREADY':1,
    'RID':4,'RDATA':32,'RLAST':1,'RVALID':1,'RREADY':1,
}
for name in ('axi_master_if','axi_slave_if'):
    text = (root/'interfaces'/f'{name}.sv').read_text()
    declared = {}
    for msb, lsb, signal in re.findall(r'\blogic\s+(?:\[(\d+):(\d+)\]\s+)?(\w+)', text):
        declared[signal] = int(msb)-int(lsb)+1 if msb else 1
    assert declared == expected, (name, declared, expected)
    for role in ('master','slave'):
        body=re.search(r'\bmodport\s+'+role+r'\s*\((.*?)\);',text,re.S).group(1)
        input_names,output_names=body.replace('input ','',1).split('output ')
        ins=set(re.findall(r'\w+',input_names)); outs=set(re.findall(r'\w+',output_names))
        assert not ins & outs and ins|outs==set(expected)
        forward={n for n in expected if n not in ('ACLK','ARESETn') and (n.startswith(('AW','AR','W')) and not n.endswith('READY')) or n in ('BREADY','RREADY')}
        assert outs == (forward if role=='master' else set(expected)-forward-{'ACLK','ARESETn'})
    assert len(re.findall(r'assert property',text))==5
    print(f'PASS {name}: 34/34 names and widths, both modports, 5 stability assertions, zero additional signal declarations')
for line in (root/'sim/files.f').read_text().splitlines():
    if line.startswith('+incdir+'):
        assert (root/'sim'/line.removeprefix('+incdir+')).is_dir(),line
    elif line.strip():
        assert (root/'sim'/line).is_file(),line
for package, folder in [('classes/axi_model_pkg.sv','classes'),('tb/axi_tb_pkg.sv','tb')]:
    for name in re.findall(r'`include\s+"([^"]+)"',(root/package).read_text()):
        assert (root/folder/name).is_file(),name
print('PASS file list and package include paths')
tb=(root/'tb/tb_axi_interconnect.sv').read_text()
assert len(re.findall(r'^\s*record_test_pass\("',tb,re.M))==18
print('PASS 18 directed test completion calls found')
print('SOURCE_AUDIT=PASS (not an HDL compilation or simulation)')
