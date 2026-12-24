(async function () {
  const sources = [...document.querySelectorAll('pre.mermaid-source')];
  if (!sources.length || !window.mermaid) return;

  const root = document.documentElement;
  const diagrams = sources.map(source => {
    const box = document.createElement('div');
    box.className = 'cactus-diagram';
    const view = document.createElement('div');
    view.className = 'diagram-view';
    const zoom = document.createElement('button');
    zoom.type = 'button';
    zoom.textContent = '放大查看';
    zoom.onclick = () => {
      const expanded = view.classList.toggle('expanded');
      zoom.textContent = expanded ? '适应宽度' : '放大查看';
      view.tabIndex = expanded ? 0 : -1;
    };
    source.before(box);
    box.append(view, zoom, source);
    zoom.hidden = true;
    return { source, view, zoom };
  });

  function updateZoom({ view, zoom }) {
    const chart = view.querySelector('svg');
    if (!chart) return;
    zoom.hidden = chart.viewBox.baseVal.width <= view.clientWidth;
    if (zoom.hidden && view.classList.contains('expanded')) {
      view.classList.remove('expanded');
      view.tabIndex = -1;
      zoom.textContent = '放大查看';
    }
  }
  window.addEventListener('resize', () => diagrams.forEach(updateZoom));

  let version = 0;
  async function render() {
    const current = ++version;
    const theme = root.dataset.theme === 'dark' ? 'dark' : 'default';
    mermaid.initialize({ startOnLoad: false, securityLevel: 'strict',
      suppressErrorRendering: true, theme });
    for (const [index, item] of diagrams.entries()) {
      const { source, view, zoom } = item;
      try {
        const { svg } = await mermaid.render('diagram-' + index, source.textContent);
        if (current !== version) return;
        view.innerHTML = svg;
        const chart = view.querySelector('svg');
        const width = chart.viewBox.baseVal.width;
        view.style.setProperty('--diagram-width', width + 'px');
        updateZoom(item);
        source.hidden = true;
      } catch (error) {
        if (current !== version) return;
        view.replaceChildren();
        zoom.hidden = true;
        source.hidden = false;
        console.warn('Mermaid diagram could not be rendered', error);
      }
    }
  }
  await document.fonts.ready;
  new MutationObserver(render).observe(root, { attributes: true, attributeFilter: ['data-theme'] });
  await render();
})();
