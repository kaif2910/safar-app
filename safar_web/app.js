/**
 * SAFAR Web — Ultra-Realistic Portal Logic
 * Pure Vanilla JavaScript (Zero NPM bloat)
 */

(function () {
  'use strict';

  // --- State & Storage ---
  const STATE = {
    apiUrl: localStorage.getItem('safar_api_url') || 'https://safar-app-p17n.onrender.com',
    user: JSON.parse(localStorage.getItem('safar_user') || 'null'),
    guestId: localStorage.getItem('safar_guest_id') || ('guest_' + Date.now().toString(36) + '_' + Math.random().toString(36).substr(2, 5)),
    theme: localStorage.getItem('safar_theme') || 'dark',
    currentVehicle: null,
    activeThread: null,
    chatPollInterval: null,
    callActive: null,
    callTimerInterval: null,
  };

  // Persist guest ID in localStorage
  if (!localStorage.getItem('safar_guest_id')) {
    localStorage.setItem('safar_guest_id', STATE.guestId);
  }

  // --- DOM Helpers ---
  const $ = (id) => document.getElementById(id);
  const $$ = (sel) => document.querySelectorAll(sel);

  // --- Utility Functions ---
  function normalizePlate(plate) {
    return (plate || '').replace(/[\s\-]/g, '').toUpperCase();
  }

  function maskPlate(reg) {
    const clean = normalizePlate(reg);
    if (clean.length < 6) return clean;
    return `${clean.slice(0, 4)}••${clean.slice(-2)}`;
  }

  function showToast(message, type = 'success') {
    const container = $('toast-container');
    if (!container) return;

    const toast = document.createElement('div');
    toast.className = `toast ${type}`;
    
    let icon = '✅';
    if (type === 'warning') icon = '⚠️';
    if (type === 'error') icon = '❌';

    toast.innerHTML = `<span>${icon}</span> <span>${message}</span>`;
    container.appendChild(toast);

    setTimeout(() => {
      toast.style.opacity = '0';
      toast.style.transform = 'translateY(12px)';
      toast.style.transition = 'all 0.28s ease';
      setTimeout(() => toast.remove(), 280);
    }, 4000);
  }

  function getVehicleIcon(make) {
    const m = (make || '').toLowerCase();
    if (m.includes('activa') || m.includes('scooter') || m.includes('bike') || m.includes('pulsar') || m.includes('bullet') || m.includes('jupiter')) {
      return '🛵';
    }
    if (m.includes('truck') || m.includes('commercial') || m.includes('tempo') || m.includes('bolero') || m.includes('eeco')) {
      return '🚚';
    }
    if (m.includes('ev') || m.includes('nexon') || m.includes('creta') || m.includes('xuv') || m.includes('city') || m.includes('wagon')) {
      return '🚘';
    }
    return '🚗';
  }

  function formatMakeName(rawMake) {
    if (!rawMake) return 'Registered Vehicle';
    let s = rawMake.trim();
    if (/wagner\s*r/i.test(s)) return 'Maruti Wagon R';
    return s.charAt(0).toUpperCase() + s.slice(1);
  }

  // --- API Request Wrapper ---
  async function apiCall(endpoint, options = {}) {
    const url = `${STATE.apiUrl.replace(/\/+$/, '')}${endpoint}`;
    const defaultHeaders = {
      'Content-Type': 'application/json',
      'Accept': 'application/json'
    };

    options.headers = { ...defaultHeaders, ...(options.headers || {}) };

    try {
      const resp = await fetch(url, options);
      const data = await resp.json().catch(() => ({}));

      if (!resp.ok) {
        throw new Error(data.error || `Server error (${resp.status})`);
      }
      return data;
    } catch (err) {
      console.warn(`[SAFAR API Error] ${endpoint}:`, err);
      throw err;
    }
  }

  // --- Backend Health Check ---
  async function checkBackendHealth() {
    const statusPill = $('backend-status');
    const dot = statusPill ? statusPill.querySelector('.status-dot') : null;
    const label = statusPill ? statusPill.querySelector('.status-label') : null;

    try {
      const data = await apiCall('/health');
      if (data && data.status === 'ok') {
        if (dot) dot.className = 'status-dot online';
        if (label) {
          const isLocal = STATE.apiUrl.includes('127.0.0.1') || STATE.apiUrl.includes('localhost');
          label.textContent = isLocal ? 'Local: 8787' : 'Cloud Online';
        }
      }
    } catch (e) {
      if (dot) dot.className = 'status-dot error';
      if (label) label.textContent = 'Offline / Retrying';
    }
  }

  // --- Theme Management ---
  function applyTheme(theme) {
    STATE.theme = theme;
    localStorage.setItem('safar_theme', theme);
    const body = document.body;
    const icon = $('theme-icon');

    if (theme === 'light') {
      body.classList.remove('dark-mode');
      body.classList.add('light-mode');
      if (icon) icon.textContent = '☀️';
    } else {
      body.classList.remove('light-mode');
      body.classList.add('dark-mode');
      if (icon) icon.textContent = '🌙';
    }
  }

  function toggleTheme() {
    applyTheme(STATE.theme === 'dark' ? 'light' : 'dark');
  }

  // --- Auth UI Management ---
  function updateAuthUI() {
    const slot = $('auth-header-slot');
    const lockedBanner = $('locked-guest-banner');
    const unlockedPanel = $('unlocked-user-panel');

    if (STATE.user) {
      // User is logged in
      if (slot) {
        slot.innerHTML = `
          <div class="user-profile-badge">
            <span>👤</span>
            <span class="user-name">${escapeHtml(STATE.user.name)}</span>
            <button id="btn-logout-header" class="btn-logout" title="Sign Out">Sign Out</button>
          </div>
        `;
        const btnLogout = $('btn-logout-header');
        if (btnLogout) btnLogout.addEventListener('click', handleLogout);
      }

      const loggedName = $('logged-user-name');
      const loggedRole = $('logged-user-role');
      if (loggedName) loggedName.textContent = STATE.user.name;
      if (loggedRole) loggedRole.textContent = (STATE.user.role || 'Citizen').toUpperCase();

      if (lockedBanner) lockedBanner.style.display = 'none';
      if (unlockedPanel) {
        unlockedPanel.style.display = STATE.currentVehicle ? 'block' : 'none';
      }

      if (STATE.currentVehicle) {
        loadChatThread(STATE.currentVehicle.reg);
      }

    } else {
      // Guest mode
      if (slot) {
        slot.innerHTML = `
          <button id="btn-open-auth" class="btn btn-glass-cyan">
            <span>🔑</span> <span>Sign In</span>
          </button>
        `;
        const btnOpen = $('btn-open-auth');
        if (btnOpen) btnOpen.addEventListener('click', () => openAuthModal());
      }

      if (lockedBanner) lockedBanner.style.display = 'block';
      if (unlockedPanel) unlockedPanel.style.display = 'none';
      stopChatPolling();
    }
  }

  function handleLogout() {
    STATE.user = null;
    localStorage.removeItem('safar_user');
    updateAuthUI();
    showToast('Signed out successfully.');
  }

  // --- Modal Helpers ---
  function openModal(modalId) {
    const el = $(modalId);
    if (el) el.style.display = 'flex';
  }

  function closeModal(modalId) {
    const el = $(modalId);
    if (el) el.style.display = 'none';
  }

  function openAuthModal(forLockedAction = false) {
    const prompt = $('auth-prompt-banner');
    if (prompt) {
      prompt.style.display = forLockedAction ? 'block' : 'none';
    }
    switchAuthTab('login');
    openModal('auth-modal');
  }

  function switchAuthTab(tab) {
    const tabLogin = $('tab-login');
    const tabReg = $('tab-register');
    const formLogin = $('login-form');
    const formReg = $('register-form');

    if (tab === 'login') {
      if (tabLogin) tabLogin.classList.add('active');
      if (tabReg) tabReg.classList.remove('active');
      if (formLogin) formLogin.style.display = 'block';
      if (formReg) formReg.style.display = 'none';
    } else {
      if (tabLogin) tabLogin.classList.remove('active');
      if (tabReg) tabReg.classList.add('active');
      if (formLogin) formLogin.style.display = 'none';
      if (formReg) formReg.style.display = 'block';
    }
  }

  // --- Vehicle Lookup ---
  async function handleVehicleSearch(plate) {
    const clean = normalizePlate(plate);
    if (!clean) {
      showToast('Please enter a vehicle registration number.', 'warning');
      return;
    }

    const btn = $('btn-search-plate');
    const spinner = btn ? btn.querySelector('.btn-spinner') : null;
    const btnText = btn ? btn.querySelector('.btn-text') : null;

    if (spinner) spinner.style.display = 'inline-block';
    if (btnText) btnText.textContent = 'Verifying...';
    if (btn) btn.disabled = true;

    const resultSec = $('vehicle-result-section');
    const notFoundCard = $('vehicle-not-found');
    const foundCard = $('vehicle-found');

    try {
      const data = await apiCall(`/api/v1/vehicles/lookup?registration=${encodeURIComponent(clean)}`);

      STATE.currentVehicle = {
        id: data.id,
        reg: clean,
        maskedReg: data.maskedReg || maskPlate(clean),
        make: formatMakeName(data.make),
        colour: data.colour ? (data.colour.charAt(0).toUpperCase() + data.colour.slice(1)) : 'Standard Color',
        passCode: data.passCode || '',
        verification: data.verification || 'verified'
      };

      // Populate Realistic Plate and Vehicle Meta
      $('found-plate-masked').textContent = STATE.currentVehicle.maskedReg;
      $('found-vehicle-make').textContent = STATE.currentVehicle.make;
      $('found-vehicle-colour').textContent = STATE.currentVehicle.colour;
      
      const vIcon = $('found-vehicle-icon');
      if (vIcon) vIcon.textContent = getVehicleIcon(STATE.currentVehicle.make);

      if (notFoundCard) notFoundCard.style.display = 'none';
      if (foundCard) foundCard.style.display = 'block';
      if (resultSec) resultSec.style.display = 'block';

      // Update advanced options view
      updateAuthUI();

      // Smooth scroll
      resultSec.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
      showToast(`Vehicle verified: ${STATE.currentVehicle.maskedReg}`);

    } catch (err) {
      STATE.currentVehicle = null;
      if (foundCard) foundCard.style.display = 'none';
      
      const label = $('searched-plate-label');
      if (label) label.textContent = clean;

      if (notFoundCard) notFoundCard.style.display = 'flex';
      if (resultSec) resultSec.style.display = 'block';

      resultSec.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
      showToast(`Vehicle ${clean} is not registered on SAFAR.`, 'warning');
    } finally {
      if (spinner) spinner.style.display = 'none';
      if (btnText) btnText.textContent = 'Check Vehicle';
      if (btn) btn.disabled = false;
    }
  }

  // --- Pre-Defined Quick Alert Dispatch + WhatsApp Link ---
  async function sendQuickAlert(issue, desc, btnEl) {
    if (!STATE.currentVehicle) {
      showToast('Please enter a vehicle registration number first.', 'warning');
      return;
    }

    const originalHtml = btnEl.innerHTML;
    btnEl.innerHTML = `<span class="btn-spinner" style="display:inline-block;"></span> <span style="font-size:0.85rem;">Sending alert...</span>`;
    btnEl.disabled = true;

    const reporterId = STATE.user ? STATE.user.id : STATE.guestId;

    try {
      let result;
      try {
        result = await apiCall('/api/v1/quick-alert', {
          method: 'POST',
          body: JSON.stringify({
            reg: STATE.currentVehicle.reg,
            issue: issue,
            desc: desc,
            reporterId: reporterId
          })
        });
      } catch (quickErr) {
        // Fallback to standard /reports
        const repRes = await apiCall('/api/v1/reports', {
          method: 'POST',
          body: JSON.stringify({
            reg: STATE.currentVehicle.reg,
            issue: issue,
            desc: desc,
            reporterId: reporterId
          })
        });

        // Open chat thread as well
        const chatRes = await apiCall('/api/v1/chats', {
          method: 'POST',
          body: JSON.stringify({
            reg: STATE.currentVehicle.reg,
            reporterId: reporterId
          })
        }).catch(() => null);

        if (chatRes && chatRes.thread) {
          await apiCall(`/api/v1/chats/${chatRes.thread.id}/messages`, {
            method: 'POST',
            body: JSON.stringify({
              text: `🚨 [Quick Alert] ${issue}: ${desc}`,
              senderId: reporterId
            })
          }).catch(() => null);
        }

        result = {
          status: 'sent',
          report: repRes.report
        };
      }

      // Populate Success Modal
      const refId = result.report ? result.report.ref : 'SAF-' + new Date().getFullYear() + '-0001';
      $('confirm-ref-id').textContent = refId;
      $('confirm-plate').textContent = STATE.currentVehicle.maskedReg;
      $('confirm-issue').textContent = issue;

      // WhatsApp Emergency Alert Message Generation
      const waBtn = $('btn-whatsapp-share');
      if (waBtn) {
        const waText = `🚨 *SAFAR Emergency Vehicle Alert*\n` +
          `Vehicle: ${STATE.currentVehicle.maskedReg} (${STATE.currentVehicle.make})\n` +
          `Issue: *${issue}*\n` +
          `Note: ${desc}\n` +
          `Ref ID: ${refId}\n\n` +
          `Delivered anonymously via SAFAR Portal (https://safar-app-p17n.onrender.com)`;
        waBtn.href = `https://api.whatsapp.com/send?text=${encodeURIComponent(waText)}`;
      }

      openModal('success-modal');
      showToast(`Alert dispatched to owner! Ref: ${refId}`);

      // Refresh chat if logged in
      if (STATE.user && STATE.currentVehicle) {
        loadChatThread(STATE.currentVehicle.reg);
      }

    } catch (err) {
      showToast(err.message || 'Failed to dispatch alert. Please try again.', 'error');
    } finally {
      btnEl.innerHTML = originalHtml;
      btnEl.disabled = false;
    }
  }

  // --- Real-Time Chat Thread ---
  async function loadChatThread(reg) {
    if (!STATE.user || !reg) return;

    try {
      const reporterId = STATE.user.id;
      const res = await apiCall('/api/v1/chats', {
        method: 'POST',
        body: JSON.stringify({ reg: reg, reporterId: reporterId })
      });

      if (res && res.thread) {
        STATE.activeThread = res.thread;
        renderChatMessages(res.thread.messages || []);
        const card = $('chat-stream-card');
        if (card) card.style.display = 'block';

        startChatPolling();
      }
    } catch (e) {
      console.warn('Could not load chat thread:', e);
    }
  }

  function renderChatMessages(messages) {
    const box = $('chat-messages-box');
    if (!box) return;

    if (!messages || messages.length === 0) {
      box.innerHTML = `<div class="chat-bubble system">No messages yet. Send a note to the owner below.</div>`;
      return;
    }
    
    box.innerHTML = messages.map(msg => {
      if (msg.isSystem) {
        return `<div class="chat-bubble system">${escapeHtml(msg.text)}</div>`;
      }
      
      const isFromMe = msg.fromReporter;
      const bubbleClass = isFromMe ? 'from-me' : 'from-owner';
      const senderName = isFromMe ? 'You' : (msg.senderAlias || 'Vehicle Owner');
      const timeStr = formatTime(msg.at);

      return `
        <div class="chat-bubble ${bubbleClass}">
          <div class="bubble-content">${escapeHtml(msg.text)}</div>
          <div class="bubble-meta">${senderName} • ${timeStr}</div>
        </div>
      `;
    }).join('');

    box.scrollTop = box.scrollHeight;
  }

  function startChatPolling() {
    stopChatPolling();
    STATE.chatPollInterval = setInterval(async () => {
      if (!STATE.activeThread || !STATE.user) return;
      try {
        const chats = await apiCall('/api/v1/chats');
        if (chats && Array.isArray(chats.chats)) {
          const thread = chats.chats.find(c => c.id === STATE.activeThread.id);
          if (thread && thread.messages) {
            renderChatMessages(thread.messages);
          }
        }
      } catch (e) {}
    }, 3500);
  }

  function stopChatPolling() {
    if (STATE.chatPollInterval) {
      clearInterval(STATE.chatPollInterval);
      STATE.chatPollInterval = null;
    }
  }

  // --- Send Custom Message ---
  async function handleSendCustomMessage(text) {
    if (!text.trim() || !STATE.currentVehicle || !STATE.user) return;

    const btn = $('btn-send-custom-msg');
    const input = $('custom-msg-input');

    if (btn) btn.disabled = true;

    try {
      let threadId = STATE.activeThread ? STATE.activeThread.id : null;
      if (!threadId) {
        const res = await apiCall('/api/v1/chats', {
          method: 'POST',
          body: JSON.stringify({ reg: STATE.currentVehicle.reg, reporterId: STATE.user.id })
        });
        if (res && res.thread) {
          threadId = res.thread.id;
          STATE.activeThread = res.thread;
        }
      }

      await apiCall(`/api/v1/chats/${threadId}/messages`, {
        method: 'POST',
        body: JSON.stringify({
          text: text.trim(),
          senderId: STATE.user.id
        })
      });

      if (input) input.value = '';
      const counter = $('char-counter');
      if (counter) counter.textContent = '0 / 250';

      showToast('Custom message delivered to owner!');
      loadChatThread(STATE.currentVehicle.reg);

    } catch (err) {
      showToast(err.message || 'Failed to send message', 'error');
    } finally {
      if (btn) btn.disabled = false;
    }
  }

  // --- Masked Audio Call ---
  async function handleStartCall() {
    if (!STATE.currentVehicle || !STATE.user) {
      openAuthModal(true);
      return;
    }

    try {
      const res = await apiCall('/api/v1/calls', {
        method: 'POST',
        body: JSON.stringify({
          reg: STATE.currentVehicle.reg,
          callerId: STATE.user.id
        })
      });

      STATE.callActive = res.call;
      
      $('call-status-label').textContent = 'Ringing Owner...';
      $('call-callee-label').textContent = res.call.calleeLabel || `Owner • ${STATE.currentVehicle.maskedReg}`;
      $('call-timer').textContent = '00:00';

      // WhatsApp call ping link
      const waCallPing = $('btn-whatsapp-call-ping');
      if (waCallPing) {
        const pingMsg = `📞 *Urgent SAFAR Audio Call*\nA citizen is requesting an urgent anonymous call regarding your vehicle (${STATE.currentVehicle.maskedReg}). Please check your SAFAR app now.`;
        waCallPing.href = `https://api.whatsapp.com/send?text=${encodeURIComponent(pingMsg)}`;
      }

      openModal('call-modal');

      // Optimistic simulated connect after 2.5s
      setTimeout(() => {
        if (!STATE.callActive) return;
        $('call-status-label').textContent = 'Connected (Relay)';
        startCallTimer();
      }, 2500);

    } catch (err) {
      showToast(err.message || 'Call could not be started', 'error');
    }
  }

  function startCallTimer() {
    let seconds = 0;
    if (STATE.callTimerInterval) clearInterval(STATE.callTimerInterval);
    
    STATE.callTimerInterval = setInterval(() => {
      seconds++;
      const m = String(Math.floor(seconds / 60)).padStart(2, '0');
      const s = String(seconds % 60).padStart(2, '0');
      const timer = $('call-timer');
      if (timer) timer.textContent = `${m}:${s}`;
    }, 1000);
  }

  async function handleEndCall() {
    if (STATE.callTimerInterval) {
      clearInterval(STATE.callTimerInterval);
      STATE.callTimerInterval = null;
    }

    if (STATE.callActive) {
      try {
        await apiCall(`/api/v1/calls/${STATE.callActive.id}/end`, { method: 'POST' });
      } catch (e) {}
      STATE.callActive = null;
    }

    closeModal('call-modal');
    showToast('Call ended. Masked relay disconnected.');
  }

  // --- Auth Handlers ---
  async function handleLoginSubmit(e) {
    e.preventDefault();
    const ident = $('login-identifier').value.trim();
    const pass = $('login-password').value;

    const btn = $('btn-submit-login');
    const spinner = btn ? btn.querySelector('.btn-spinner') : null;
    const btnText = btn ? btn.querySelector('.btn-text') : null;

    if (spinner) spinner.style.display = 'inline-block';
    if (btnText) btnText.textContent = 'Verifying...';
    if (btn) btn.disabled = true;

    try {
      const res = await apiCall('/api/v1/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email: ident, password: pass })
      });

      STATE.user = res.user;
      localStorage.setItem('safar_user', JSON.stringify(res.user));

      closeModal('auth-modal');
      updateAuthUI();
      showToast(`Welcome back, ${res.user.name}!`);

    } catch (err) {
      showToast(err.message || 'Invalid login credentials', 'error');
    } finally {
      if (spinner) spinner.style.display = 'none';
      if (btnText) btnText.textContent = 'Sign In';
      if (btn) btn.disabled = false;
    }
  }

  async function handleRegisterSubmit(e) {
    e.preventDefault();
    const name = $('reg-name').value.trim();
    const email = $('reg-email').value.trim();
    const pass = $('reg-password').value;
    const role = $('reg-role').value;

    const btn = $('btn-submit-register');
    const spinner = btn ? btn.querySelector('.btn-spinner') : null;
    const btnText = btn ? btn.querySelector('.btn-text') : null;

    if (spinner) spinner.style.display = 'inline-block';
    if (btnText) btnText.textContent = 'Creating...';
    if (btn) btn.disabled = true;

    try {
      const res = await apiCall('/api/v1/auth/register', {
        method: 'POST',
        body: JSON.stringify({ name, email, password: pass, role })
      });

      STATE.user = res.user;
      localStorage.setItem('safar_user', JSON.stringify(res.user));

      closeModal('auth-modal');
      updateAuthUI();
      showToast(`Account created! Welcome to SAFAR, ${res.user.name}.`);

    } catch (err) {
      showToast(err.message || 'Registration failed', 'error');
    } finally {
      if (spinner) spinner.style.display = 'none';
      if (btnText) btnText.textContent = 'Create Account';
      if (btn) btn.disabled = false;
    }
  }

  // --- Backend Settings ---
  function openSettingsModal() {
    const input = $('api-url-input');
    if (input) input.value = STATE.apiUrl;
    openModal('settings-modal');
  }

  async function handleTestConnection() {
    const input = $('api-url-input');
    const testUrl = (input ? input.value : STATE.apiUrl).replace(/\/+$/, '');
    
    showToast(`Testing ${testUrl}...`);
    try {
      const resp = await fetch(`${testUrl}/health`);
      const data = await resp.json();
      if (data && data.status === 'ok') {
        showToast(`Connected successfully! Engine: ${data.engine}`);
      } else {
        showToast('Server responded but health status was not ok', 'warning');
      }
    } catch (e) {
      showToast(`Could not connect: ${e.message}`, 'error');
    }
  }

  function handleSaveSettings() {
    const input = $('api-url-input');
    if (!input || !input.value.trim()) return;

    STATE.apiUrl = input.value.trim().replace(/\/+$/, '');
    localStorage.setItem('safar_api_url', STATE.apiUrl);
    closeModal('settings-modal');
    checkBackendHealth();
    showToast(`API Base URL saved: ${STATE.apiUrl}`);
  }

  // --- Helper String Formatters ---
  function escapeHtml(str) {
    if (!str) return '';
    return String(str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function formatTime(isoStr) {
    if (!isoStr) return '';
    try {
      const d = new Date(isoStr);
      return d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    } catch (e) {
      return '';
    }
  }

  // --- Initialize Event Listeners ---
  function initEvents() {
    // Theme toggle
    const themeBtn = $('theme-toggle');
    if (themeBtn) themeBtn.addEventListener('click', toggleTheme);

    // Plate input formatting (no spaces, all uppercase)
    const plateInput = $('vehicle-input');
    if (plateInput) {
      plateInput.addEventListener('input', (e) => {
        const val = e.target.value.replace(/[\s\-]/g, '').toUpperCase();
        e.target.value = val;
      });
    }

    // Plate search form
    const plateForm = $('plate-form');
    if (plateForm) {
      plateForm.addEventListener('submit', () => {
        handleVehicleSearch(plateInput.value);
      });
    }

    // Quick Alerts Click
    $$('.quick-alert-card').forEach(card => {
      card.addEventListener('click', () => {
        const issue = card.dataset.issue;
        const desc = card.dataset.desc;
        sendQuickAlert(issue, desc, card);
      });
    });

    // Locked buttons -> Open Auth
    const btnUnlockMsg = $('btn-unlock-custom-msg');
    if (btnUnlockMsg) btnUnlockMsg.addEventListener('click', () => openAuthModal(true));

    const btnUnlockCall = $('btn-unlock-call');
    if (btnUnlockCall) btnUnlockCall.addEventListener('click', () => openAuthModal(true));

    // Custom message textarea character counter
    const customInput = $('custom-msg-input');
    const charCounter = $('char-counter');
    if (customInput && charCounter) {
      customInput.addEventListener('input', () => {
        charCounter.textContent = `${customInput.value.length} / 250`;
      });
    }

    // Custom message submit
    const customMsgForm = $('custom-msg-form');
    if (customMsgForm) {
      customMsgForm.addEventListener('submit', () => {
        handleSendCustomMessage(customInput.value);
      });
    }

    // Masked call buttons
    const btnStartCall = $('btn-start-call');
    if (btnStartCall) btnStartCall.addEventListener('click', handleStartCall);

    const btnEndCall = $('btn-end-call');
    if (btnEndCall) btnEndCall.addEventListener('click', handleEndCall);

    // Refresh chat feed
    const btnRefreshChat = $('btn-refresh-chat');
    if (btnRefreshChat) {
      btnRefreshChat.addEventListener('click', () => {
        if (STATE.currentVehicle) loadChatThread(STATE.currentVehicle.reg);
      });
    }

    // Auth modal tabs
    const tabLogin = $('tab-login');
    if (tabLogin) tabLogin.addEventListener('click', () => switchAuthTab('login'));

    const tabReg = $('tab-register');
    if (tabReg) tabReg.addEventListener('click', () => switchAuthTab('register'));

    // Auth forms
    const loginForm = $('login-form');
    if (loginForm) loginForm.addEventListener('submit', handleLoginSubmit);

    const regForm = $('register-form');
    if (regForm) regForm.addEventListener('submit', handleRegisterSubmit);

    // Password show/hide toggle
    $$('.toggle-pwd-btn').forEach(btn => {
      btn.addEventListener('click', () => {
        const targetId = btn.dataset.target;
        const input = $(targetId);
        if (input) {
          input.type = input.type === 'password' ? 'text' : 'password';
        }
      });
    });

    // Close modal buttons
    const btnCloseAuth = $('btn-close-auth');
    if (btnCloseAuth) btnCloseAuth.addEventListener('click', () => closeModal('auth-modal'));

    const btnCloseSuccess = $('btn-close-success');
    if (btnCloseSuccess) btnCloseSuccess.addEventListener('click', () => closeModal('success-modal'));

    const btnCloseSettings = $('btn-close-settings');
    if (btnCloseSettings) btnCloseSettings.addEventListener('click', () => closeModal('settings-modal'));

    // Settings modal triggers
    const backendStatus = $('backend-status');
    if (backendStatus) backendStatus.addEventListener('click', openSettingsModal);

    const linkSettings = $('link-settings');
    if (linkSettings) linkSettings.addEventListener('click', (e) => {
      e.preventDefault();
      openSettingsModal();
    });

    const btnTestConn = $('btn-test-connection');
    if (btnTestConn) btnTestConn.addEventListener('click', handleTestConnection);

    const btnSaveSettings = $('btn-save-settings');
    if (btnSaveSettings) btnSaveSettings.addEventListener('click', handleSaveSettings);

    // Preset buttons in settings
    $$('.btn-preset').forEach(btn => {
      btn.addEventListener('click', () => {
        $('api-url-input').value = btn.dataset.url;
      });
    });

    // Close modals on clicking backdrop
    $$('.modal-overlay').forEach(overlay => {
      overlay.addEventListener('click', (e) => {
        if (e.target === overlay) {
          overlay.style.display = 'none';
        }
      });
    });
  }

  // --- App Initialization ---
  function init() {
    applyTheme(STATE.theme);
    initEvents();
    updateAuthUI();
    checkBackendHealth();
    setInterval(checkBackendHealth, 30000);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }

})();
