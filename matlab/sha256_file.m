function h=sha256_file(fp)
% Windows file hashing; no MATLAB Java runtime dependency.
assert(isfile(fp),'Missing file to hash');
[status,out]=system(sprintf('certutil -hashfile "%s" SHA256',fp));
assert(status==0,'SHA-256 tool failed: %s',out);
h=regexp(out,'(?m)^[0-9a-fA-F]{64}\s*$','match','once');
assert(~isempty(h),'SHA-256 tool returned no digest');
h=lower(strtrim(h));
end
