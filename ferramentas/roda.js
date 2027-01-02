// Compila e executa um programa no Turbo Pascal 5.5 dentro da pagina do 286 (PCjs), sem rede.
// uso: node roda.js <index.html offline> <hd.img> <disquete.img> <PROGRAMA> <segundos> [disquete-de-volta.img]
// O disquete (720K) leva o PROGRAMA.PAS em ASCII/CRLF; o HD precisa ter C:\TP\TPC.EXE.
// Antes, uma vez: npm install && npx playwright install chromium (nesta pasta)
const { chromium } = require('playwright');
const path = require('path');

const [html, hd, disco, prog, seg, volta] = process.argv.slice(2);

(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ acceptDownloads: true });
  p.on('dialog', (d) => d.accept());
  await p.goto('file://' + path.resolve(html));
  await p.waitForSelector('#reiniciar:not([disabled])', { timeout: 40000 });

  // O texto da tela, lido direto da memoria de video (modo texto, 80 x 25)
  const tela = () =>
    p.evaluate(() => {
      const bus = PCjs.components.find((c) => c.type == 'Computer').bus;
      const r = [];
      for (let y = 0; y < 25; y++) {
        let s = '';
        for (let x = 0; x < 80; x++) {
          const c = bus.getByteDirect(0xb8000 + (y * 80 + x) * 2);
          s += c >= 32 && c < 127 ? String.fromCharCode(c) : ' ';
        }
        r.push(s.trimEnd());
      }
      return r.filter((l) => l).join('\n');
    });

  // Espera a tela casar com re; se nao casar em ms, mostra a tela e sai
  const ate = async (re, ms) => {
    const t = Date.now();
    while (Date.now() - t < ms) {
      if (re.test(await tela())) return;
      await p.waitForTimeout(300);
    }
    console.log('TEMPO ESGOTADO esperando ' + re + '\n' + (await tela()));
    process.exit(1);
  };

  // Digita s e tecla Enter
  const tecla = async (s) => {
    for (const c of s + '\n') {
      await p.keyboard.press(c == '\n' ? 'Enter' : c, { delay: 60 });
      await p.waitForTimeout(90);
    }
  };

  const pronto = /B:\\>$/;
  await p.setInputFiles('[data-drive="hd"] input', hd);
  await p.setInputFiles('[data-drive="1"] input', disco);
  await ate(/C:\\>$/, 45000);
  await tecla('b:');
  await ate(pronto, 10000);

  await tecla('c:\\tp\\tpc /m ' + prog + ' > log.txt');
  await p.waitForTimeout(1500);
  await ate(pronto, 30000);
  await tecla(prog + ' > out.txt');
  await p.waitForTimeout(1500);
  await ate(pronto, seg * 1000);

  await tecla('cls');
  await tecla('type log.txt');
  await tecla('type out.txt');
  await p.waitForTimeout(2500);
  console.log(await tela());

  if (volta) {
    const [d] = await Promise.all([
      p.waitForEvent('download'),
      p.click('[data-drive="1"] .baixar'),
    ]);
    await d.saveAs(volta);
  }
  await b.close();
})();
