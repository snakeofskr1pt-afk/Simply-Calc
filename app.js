/**
 * Simply Calc - UI logic only.
 * Мінімальна логіка для живого прев'ю.
 * Хочеш - викинь це і керуй з Go через події/HTTP.
 */
(() => {
  const exprEl = document.getElementById('expr');
  const valueEl = document.getElementById('value');
  const keys = document.querySelector('.keys');

  const state = {
    current: '0',
    previous: null,
    operator: null,
    justEvaluated: false,
  };

  const opSymbol = { '+': '+', '-': '−', '*': '×', '/': '÷' };

  function render() {
    valueEl.textContent = state.current;
    if (state.previous !== null && state.operator) {
      exprEl.textContent = `${formatNum(state.previous)} ${opSymbol[state.operator] || state.operator}`;
    } else {
      exprEl.innerHTML = '&nbsp;';
    }
  }

  function formatNum(n) {
    const s = String(n);
    if (!s.includes('.')) return s;
    // прибираємо хвостові нулі
    return s.replace(/\.?0+$/, '');
  }

  function inputDigit(d) {
    if (state.justEvaluated) {
      state.current = d;
      state.justEvaluated = false;
      return render();
    }
    if (state.current === '0') state.current = d;
    else if (state.current === '-0') state.current = '-' + d;
    else if (state.current.replace('-', '').length < 16) state.current += d;
    render();
  }

  function inputDot() {
    if (state.justEvaluated) {
      state.current = '0.';
      state.justEvaluated = false;
      return render();
    }
    if (!state.current.includes('.')) state.current += '.';
    render();
  }

  function clearAll() {
    state.current = '0';
    state.previous = null;
    state.operator = null;
    state.justEvaluated = false;
    render();
  }

  function toggleSign() {
    if (state.current === '0') return;
    state.current = state.current.startsWith('-') ? state.current.slice(1) : '-' + state.current;
    render();
  }

  function percent() {
    const n = Number(state.current);
    if (!Number.isFinite(n)) return;
    state.current = formatNum(n / 100);
    render();
  }

  function setOperator(op) {
    const currentNum = Number(state.current);

    if (state.operator && state.previous !== null && !state.justEvaluated) {
      // ланцюжок: 2 + 3 + ...
      const result = compute(state.previous, currentNum, state.operator);
      state.previous = result;
      state.current = formatNum(result);
    } else {
      state.previous = currentNum;
    }

    state.operator = op;
    state.justEvaluated = false;
    state.current = '0';
    // показуємо попереднє значення як "поточне" до вводу нового
    valueEl.textContent = formatNum(state.previous);
    exprEl.textContent = `${formatNum(state.previous)} ${opSymbol[op] || op}`;
  }

  function compute(a, b, op) {
    switch (op) {
      case '+': return a + b;
      case '-': return a - b;
      case '*': return a * b;
      case '/': return b === 0 ? NaN : a / b;
      default: return b;
    }
  }

  function equals() {
    if (state.operator === null || state.previous === null) return;
    const a = state.previous;
    const b = Number(state.current);
    const result = compute(a, b, state.operator);

    exprEl.textContent = `${formatNum(a)} ${opSymbol[state.operator]} ${formatNum(b)} =`;
    state.current = Number.isFinite(result) ? formatNum(result) : 'Error';
    state.previous = null;
    state.operator = null;
    state.justEvaluated = true;
    valueEl.textContent = state.current;
  }

  function handleAction(btn) {
    const action = btn.dataset.action;
    switch (action) {
      case 'digit': return inputDigit(btn.dataset.digit);
      case 'dot': return inputDot();
      case 'clear': return clearAll();
      case 'sign': return toggleSign();
      case 'percent': return percent();
      case 'op': return setOperator(btn.dataset.op);
      case 'equals': return equals();
    }
  }

  keys.addEventListener('click', (e) => {
    const btn = e.target.closest('button[data-action]');
    if (!btn) return;
    handleAction(btn);
  });

  // Клавіатура (зручно для дебагу)
  window.addEventListener('keydown', (e) => {
    if (e.key >= '0' && e.key <= '9') return inputDigit(e.key);
    if (e.key === '.' || e.key === ',') return inputDot();
    if (e.key === '+') return setOperator('+');
    if (e.key === '-') return setOperator('-');
    if (e.key === '*') return setOperator('*');
    if (e.key === '/') { e.preventDefault(); return setOperator('/'); }
    if (e.key === 'Enter' || e.key === '=') return equals();
    if (e.key === 'Escape') return clearAll();
    if (e.key === 'Backspace') {
      if (state.justEvaluated) return clearAll();
      state.current = state.current.length > 1 ? state.current.slice(0, -1) : '0';
      if (state.current === '-') state.current = '0';
      return render();
    }
  });

  render();
})();
