function save_pdf(f, fname)
%SAVE_PDF  Vector PDF export via a temporary folder (Google-Drive safe).
tmp = [tempname '.pdf'];
exportgraphics(f, tmp, 'ContentType', 'vector');
copyfile(tmp, fname, 'f'); delete(tmp);
close(f);
end
