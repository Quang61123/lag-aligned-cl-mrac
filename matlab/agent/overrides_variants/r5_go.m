% No-argument entry point for matlab -batch: runs r5_driver on this repository with 20 workers.
root = fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))));
r5_driver(root, 20);
