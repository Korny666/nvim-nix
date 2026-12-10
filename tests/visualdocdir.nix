# Testet die fertige Neovim-Konfiguration headless gegen eine Probe-Collection
# (wie tools/vim-test/run.sh in VisualDocDir).
{
  runCommand,
  git,
  coreutils,
  nvim,
}:
runCommand "visualdocdir-nvim-test"
  {
    nativeBuildInputs = [
      nvim
      git
      coreutils
    ];
  }
  ''
    export HOME=$TMPDIR/home
    mkdir -p "$HOME"
    coll=$TMPDIR/coll
    mkdir -p "$coll/Doc"
    printf '{\n  # vdd:documents:begin\n  # vdd:documents:end\n}\n' > "$coll/flake.nix"
    printf 'urn:uuid:0d3a6c1e-0000-4a8e-9a0b-000000000000\n' > "$coll/Doc/name.txt"
    printf 'article\n' > "$coll/Doc/type.txt"
    printf '# Dokument\n' > "$coll/Doc/text.md"
    n=1
    for d in 10_A 20_B 30_C; do
      mkdir "$coll/Doc/$d"
      printf 'urn:uuid:0d3a6c1e-%s%s%s%s-4a8e-9a0b-00000000000%s\n' $n $n $n $n $n > "$coll/Doc/$d/name.txt"
      n=$((n + 1))
    done
    printf '# Alpha\n\nErster Absatz.\n\nZweiter Absatz.\n' > "$coll/Doc/10_A/text.md"
    printf '# Beta\n' > "$coll/Doc/20_B/text.md"
    printf '# Gamma\n\nSiehe [Beta](dd:urn:uuid:0d3a6c1e-2222-4a8e-9a0b-000000000002).\n' > "$coll/Doc/30_C/text.md"
    mkdir -p "$coll/src"
    printf '<script setup lang="ts">\nconst n = 1\n</script>\n' > "$coll/src/App.vue"
    (cd "$coll" && git init -q . && git add -A && git -c user.name=t -c user.email=t@t commit -qm init)

    VDD_COLL=$coll timeout 300 nvim --headless -c 'luafile ${./visualdocdir.lua}' "$coll/Doc/30_C/text.md"
    touch $out
  ''
