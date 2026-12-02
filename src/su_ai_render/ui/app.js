(function () {
  'use strict';

  const state = {
    settings: {},
    presets: [],
    profiles: [],
    history: [],
    connected: false,
    rendering: false,
    hasBefore: false,
    hasAfter: false,
    lastSeed: null,
    lastOutputPath: '',
    viewMode: 'compare',
    sliderPos: 50
  };

  const $ = (id) => document.getElementById(id);

  function callRuby(action, payload) {
    if (window.sketchup && typeof window.sketchup[action] === 'function') {
      if (payload === undefined) {
        window.sketchup[action]();
      } else if (typeof payload === 'string') {
        window.sketchup[action](payload);
      } else {
        window.sketchup[action](JSON.stringify(payload));
      }
    } else {
      console.log('[Preview Mode -> Ruby]', action, payload);
    }
  }

  let toastTimer = null;
  let reconnectTimer = null;
  let reconnectTries = 0;

  function stopAutoReconnect() {
    if (reconnectTimer) {
      clearInterval(reconnectTimer);
      reconnectTimer = null;
    }
    reconnectTries = 0;
  }

  function startAutoReconnect() {
    stopAutoReconnect();
    reconnectTimer = setInterval(() => {
      reconnectTries += 1;
      if (state.connected || reconnectTries > 18) {
        stopAutoReconnect();
        return;
      }
      callRuby('test_connection', $('serverUrlInput').value);
    }, 3000);
  }
  function showToast(msg, type) {
    const el = $('toastBanner');
    el.textContent = msg;
    el.className = 'toast' + (type ? ' ' + type : '');
    if (toastTimer) clearTimeout(toastTimer);
    toastTimer = setTimeout(() => {
      el.classList.add('hidden');
    }, 5500);
  }

  function populateSelect(selectEl, items, selectedVal, emptyLabel) {
    selectEl.innerHTML = '';
    if (emptyLabel !== null && emptyLabel !== undefined) {
      const opt = document.createElement('option');
      opt.value = '';
      opt.textContent = emptyLabel;
      selectEl.appendChild(opt);
    }
    (items || []).forEach((item) => {
      const opt = document.createElement('option');
      if (typeof item === 'string') {
        opt.value = item;
        opt.textContent = item;
      } else {
        opt.value = item.id;
        opt.textContent = item.category ? `[${item.category}] ${item.name}` : item.name;
      }
      if (opt.value === selectedVal) opt.selected = true;
      selectEl.appendChild(opt);
    });
  }

  function collectSettings() {
    const ckpt = $('checkpointSelect').value || $('checkpointManual').value.trim();
    const vae  = $('vaeSelect').value || $('vaeManual').value.trim();
    const cn   = $('controlnetSelect').value || $('controlnetManual').value.trim();
    const tileCn = $('tileCnSelect').value || $('tileCnManual').value.trim();
    return {
      server_url: $('serverUrlInput').value.trim(),
      workflow_profile: $('profileSelect').value,
      checkpoint: ckpt,
      vae_model: vae,
      controlnet_model: cn,
      tile_controlnet_model: tileCn,
      controlnet_type: $('cnTypeSelect').value,
      controlnet_strength: parseFloat($('cnStrengthSlider').value),
      tile_strength: parseFloat($('tileStrengthSlider').value),
      controlnet_end: parseFloat($('cnEndInput').value),
      hires_fix: $('hiresFixCheck').checked,
      clean_capture: $('cleanCaptureCheck').checked,
      preset_id: $('presetSelect').value,
      prompt: $('promptInput').value.trim(),
      negative_prompt: $('negPromptInput').value.trim(),
      width: parseInt($('widthInput').value, 10) || 768,
      height: parseInt($('heightInput').value, 10) || 512,
      match_viewport_ratio: $('matchRatioCheck').checked,
      auto_capture: $('autoCaptureCheck').checked,
      steps: parseInt($('stepsSlider').value, 10) || 24,
      cfg: parseFloat($('cfgSlider').value) || 6.2,
      denoise: parseFloat($('denoiseSlider').value) || 0.44,
      sampler_name: $('samplerSelect').value,
      scheduler: $('schedulerSelect').value,
      seed: parseInt($('seedInput').value, 10),
      custom_workflow_json: $('customWorkflowInput').value,
      custom_image_node_id: $('customImgNodeInput').value.trim(),
      custom_prompt_node_id: $('customPosNodeInput').value.trim(),
      custom_neg_node_id: $('customNegNodeInput').value.trim()
    };
  }

  function applySettingsToUI(s) {
    if (!s) return;
    $('serverUrlInput').value = s.server_url || 'http://127.0.0.1:8188';
    $('promptInput').value = s.prompt || '';
    $('negPromptInput').value = s.negative_prompt || '';
    $('widthInput').value = s.width || 768;
    $('heightInput').value = s.height || 512;
    $('dimBadge').textContent = `${$('widthInput').value} × ${$('heightInput').value}`;
    $('matchRatioCheck').checked = s.match_viewport_ratio !== false;
    $('cleanCaptureCheck').checked = s.clean_capture !== false;
    $('hiresFixCheck').checked = s.hires_fix !== false;
    $('denoiseSlider').value = s.denoise !== undefined ? s.denoise : 0.44;
    $('denoiseVal').textContent = Number($('denoiseSlider').value).toFixed(2);
    $('tileStrengthSlider').value = s.tile_strength !== undefined ? s.tile_strength : 0.82;
    $('tileStrengthVal').textContent = Number($('tileStrengthSlider').value).toFixed(2);
    $('cnStrengthSlider').value = s.controlnet_strength !== undefined ? s.controlnet_strength : 0.42;
    $('cnStrengthVal').textContent = Number($('cnStrengthSlider').value).toFixed(2);
    $('cnEndInput').value = s.controlnet_end || 0.88;
    $('stepsSlider').value = s.steps || 24;
    $('stepsVal').textContent = $('stepsSlider').value;
    $('cfgSlider').value = s.cfg || 6.2;
    $('cfgVal').textContent = Number($('cfgSlider').value).toFixed(1);
    $('seedInput').value = (s.seed !== undefined && s.seed !== null) ? s.seed : -1;
    $('cnTypeSelect').value = s.controlnet_type || 'canny';
    $('samplerSelect').value = s.sampler_name || 'dpmpp_2m_sde';
    $('schedulerSelect').value = s.scheduler || 'karras';
    $('checkpointManual').value = s.checkpoint || '';
    $('vaeManual').value = s.vae_model || '';
    $('tileCnManual').value = s.tile_controlnet_model || '';
    $('controlnetManual').value = s.controlnet_model || '';
    $('customWorkflowInput').value = s.custom_workflow_json || '';
    $('customImgNodeInput').value = s.custom_image_node_id || '';
    $('customPosNodeInput').value = s.custom_prompt_node_id || '';
    $('customNegNodeInput').value = s.custom_neg_node_id || '';

    if (s.preset_id) $('presetSelect').value = s.preset_id;
    if (s.workflow_profile) $('profileSelect').value = s.workflow_profile;
    updateProfileUI();
  }

  function updateProfileUI() {
    const id = $('profileSelect').value;
    const prof = state.profiles.find((p) => p.id === id);
    $('profileDesc').textContent = prof ? prof.description : '';
    const isDual = id === 'sd15_pro_hd_dual_cn';
    const usesCN = isDual || id === 'sd15_gtx1650ti_controlnet' || id === 'sdxl_remote_hq';
    $('tileStrengthBox').classList.toggle('hidden', !isDual);
    $('controlnetStrengthBox').classList.toggle('hidden', !usesCN);
  }

  function updateStageDisplay() {
    const container = $('compareContainer');
    const empty = $('emptyState');

    if (!state.hasBefore && !state.hasAfter) {
      container.classList.add('hidden');
      empty.classList.remove('hidden');
      return;
    }

    empty.classList.add('hidden');
    container.classList.remove('hidden');
    container.classList.remove('mode-before', 'mode-after', 'mode-compare');

    if (state.hasBefore && !state.hasAfter) {
      container.classList.add('mode-before');
    } else if (!state.hasBefore && state.hasAfter) {
      container.classList.add('mode-after');
    } else {
      container.classList.add('mode-' + state.viewMode);
    }
  }

  function setViewMode(mode) {
    state.viewMode = mode;
    document.querySelectorAll('.mode-btn').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.mode === mode);
    });
    updateStageDisplay();
  }

  function setRenderingState(active, progress, message) {
    state.rendering = active;
    $('btnRender').disabled = active;
    $('btnCancel').classList.toggle('hidden', !active);
    $('progressBarWrap').classList.toggle('hidden', !active);
    if (active) {
      $('progressFill').style.width = `${progress || 10}%`;
      $('progressMessage').textContent = message || 'Đang render...';
    }
  }

  function renderHistoryList(items) {
    state.history = items || [];
    $('historyCount').textContent = state.history.length;
    const box = $('historyList');
    if (!state.history.length) {
      box.innerHTML = '<div class="empty-note">Chưa có ảnh render nào.</div>';
      return;
    }
    box.innerHTML = '';
    state.history.forEach((item) => {
      const div = document.createElement('div');
      div.className = 'history-item';
      div.innerHTML = `
        <div class="history-item-top">
          <span>${escapeHtml(item.output_name || 'AI Render')}</span>
          <span>${item.elapsed_sec || 0}s</span>
        </div>
        <div class="history-item-meta">${escapeHtml(item.created_at || '')} · ${item.width}×${item.height} · Seed ${item.seed}</div>
        <div class="history-item-prompt">${escapeHtml(item.prompt || '')}</div>
      `;
      div.addEventListener('click', () => {
        callRuby('load_history_item', item);
      });
      box.appendChild(div);
    });
  }

  function escapeHtml(str) {
    return String(str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  // Event Receiver from SketchUp Ruby
  window.SUAiRender = {
    receive: function (eventName, payload) {
      switch (eventName) {
        case 'init':
          state.settings = payload.settings || {};
          state.presets = payload.presets || [];
          state.profiles = payload.profiles || [];
          populateSelect($('presetSelect'), state.presets, state.settings.preset_id, null);
          populateSelect($('profileSelect'), state.profiles, state.settings.workflow_profile, null);
          applySettingsToUI(state.settings);
          renderHistoryList(payload.history || []);
          if (payload.last_capture && payload.last_capture.data_url) {
            $('imgBefore').src = payload.last_capture.data_url;
            state.hasBefore = true;
            updateStageDisplay();
          }
          // Auto-check local ComfyUI silently on startup
          callRuby('test_connection', $('serverUrlInput').value);
          break;

        case 'connection_testing':
          $('connBadge').className = 'conn-badge testing';
          $('connBadgeText').textContent = 'Đang kết nối ComfyUI...';
          break;

        case 'connection_result':
          if (payload.connected) {
            state.connected = true;
            stopAutoReconnect();
            if (payload.server_url) $('serverUrlInput').value = payload.server_url;
            const vramGb = (payload.vram_total_mb / 1024).toFixed(1);
            $('connBadge').className = 'conn-badge connected';
            $('connBadgeText').textContent = `Đã kết nối · ${vramGb}GB VRAM`;
            if ($('btnTopLaunchComfy')) $('btnTopLaunchComfy').classList.add('hidden');

            const lowVramHint = payload.vram_total_mb > 0 && payload.vram_total_mb <= 5000
              ? '<br/><span style="color:#fbbf24;">★ Phát hiện GPU ≤ 4GB VRAM (VD: GTX 1650 Ti): Khuyên dùng SD 1.5, độ phân giải 512–768px và chạy ComfyUI với cờ --lowvram.</span>'
              : '';

            $('gpuDetails').innerHTML =
              `<b>GPU:</b> ${escapeHtml(payload.gpu_name)}<br/>` +
              `<b>VRAM:</b> ${payload.vram_free_mb} / ${payload.vram_total_mb} MB · <b>RAM:</b> ${payload.ram_total_mb} MB<br/>` +
              `<b>ComfyUI:</b> v${escapeHtml(payload.comfyui_version)} · <b>Checkpoints:</b> ${(payload.checkpoints || []).length} · <b>ControlNets:</b> ${(payload.controlnets || []).length}` +
              lowVramHint;

            const curCkpt = $('checkpointManual').value.trim() || state.settings.checkpoint;
            const ckpts = payload.checkpoints || [];
            const chosenCkpt = ckpts.includes(curCkpt) ? curCkpt : (ckpts[0] || '');
            populateSelect($('checkpointSelect'), ckpts, chosenCkpt, ckpts.length ? null : '-- Không tìm thấy Checkpoint --');
            if (chosenCkpt) $('checkpointManual').value = chosenCkpt;

            const vaes = (payload.vaes || []).filter((v) => v !== 'pixel_space');
            const curVae = $('vaeManual').value.trim() || state.settings.vae_model;
            const autoVae = vaes.find((v) => v.toLowerCase().includes('ft-mse')) || vaes[0] || '';
            const chosenVae = vaes.includes(curVae) ? curVae : autoVae;
            populateSelect($('vaeSelect'), vaes, chosenVae, '-- Dùng VAE mặc định của Checkpoint --');
            if (chosenVae) $('vaeManual').value = chosenVae;

            const cns = payload.controlnets || [];
            const curTile = $('tileCnManual').value.trim() || state.settings.tile_controlnet_model;
            const autoTile = cns.find((c) => c.toLowerCase().includes('tile')) || '';
            const chosenTile = cns.includes(curTile) ? curTile : autoTile;
            populateSelect($('tileCnSelect'), cns, chosenTile, '-- Không dùng ControlNet Tile --');
            if (chosenTile) $('tileCnManual').value = chosenTile;

            const curCn = $('controlnetManual').value.trim() || state.settings.controlnet_model;
            const autoCanny = cns.find((c) => c.toLowerCase().includes('canny')) || cns[0] || '';
            const chosenCn = cns.includes(curCn) ? curCn : autoCanny;
            populateSelect($('controlnetSelect'), cns, chosenCn, '-- Không dùng ControlNet --');
            if (chosenCn) $('controlnetManual').value = chosenCn;

            if (payload.samplers && payload.samplers.length) {
              populateSelect($('samplerSelect'), payload.samplers, state.settings.sampler_name || 'dpmpp_2m_sde', null);
            }
            if (payload.schedulers && payload.schedulers.length) {
              populateSelect($('schedulerSelect'), payload.schedulers, state.settings.scheduler || 'karras', null);
            }
            showToast('Kết nối ComfyUI thành công!', 'success');
          } else {
            state.connected = false;
            $('connBadge').className = 'conn-badge disconnected';
            $('connBadgeText').textContent = 'Chưa kết nối ComfyUI';
            if ($('btnTopLaunchComfy')) $('btnTopLaunchComfy').classList.remove('hidden');
            const launchTip = payload.can_launch
              ? `<br/><span style="color:#38bdf8;">★ Đã phát hiện ${escapeHtml(payload.detected_type)} trên máy — bấm nút <b>Bật ComfyUI</b> để khởi động tự động!</span>`
              : '';
            $('gpuDetails').innerHTML = escapeHtml(payload.error || 'Không thể kết nối ComfyUI.') + launchTip;
          }
          break;

        case 'comfy_launching':
          if (payload.server_url) $('serverUrlInput').value = payload.server_url;
          $('connBadge').className = 'conn-badge testing';
          $('connBadgeText').textContent = 'Đang khởi động ComfyUI...';
          showToast(`Đang mở ${payload.type} trên cổng ${payload.port}. Tự động kết nối lại sau vài giây...`, 'success');
          startAutoReconnect();
          break;

        case 'viewport_captured':
          $('imgBefore').src = payload.data_url;
          state.hasBefore = true;
          $('metaInfo').textContent = `Viewport: ${payload.width}×${payload.height}px`;
          $('dimBadge').textContent = `${payload.width} × ${payload.height}`;
          updateStageDisplay();
          break;

        case 'render_status':
          setRenderingState(true, payload.progress, payload.message);
          $('metaInfo').textContent = payload.message;
          break;

        case 'render_complete':
          setRenderingState(false);
          $('imgAfter').src = payload.data_url;
          state.hasAfter = true;
          state.lastSeed = payload.seed;
          state.lastOutputPath = payload.output_path || '';
          $('btnSaveAs').disabled = false;
          $('metaInfo').textContent = `Xong trong ${payload.elapsed_sec}s · ${payload.width}×${payload.height} · Seed ${payload.seed}`;
          if (payload.history) renderHistoryList(payload.history);
          setViewMode(state.hasBefore ? 'compare' : 'after');
          showToast(`Render hoàn tất (${payload.elapsed_sec}s)! Ảnh đã lưu tự động.`, 'success');
          break;

        case 'render_cancelled':
          setRenderingState(false);
          $('metaInfo').textContent = 'Đã hủy render';
          showToast(payload.message || 'Đã hủy render.', '');
          break;

        case 'render_error':
          setRenderingState(false);
          $('metaInfo').textContent = 'Lỗi render';
          showToast(payload.message || 'Render thất bại.', 'error');
          break;

        case 'history_item_loaded':
          if (payload.input_data_url) {
            $('imgBefore').src = payload.input_data_url;
            state.hasBefore = true;
          } else {
            state.hasBefore = false;
          }
          $('imgAfter').src = payload.output_data_url;
          state.hasAfter = true;
          state.lastSeed = payload.item.seed;
          state.lastOutputPath = payload.item.output_path || '';
          $('btnSaveAs').disabled = false;
          $('metaInfo').textContent = `${payload.item.output_name} · ${payload.item.width}×${payload.item.height} · Seed ${payload.item.seed}`;
          setViewMode(state.hasBefore ? 'compare' : 'after');
          break;

        case 'history_updated':
          renderHistoryList(payload.items || []);
          break;

        case 'settings_saved':
          state.settings = payload;
          showToast('Đã lưu cấu hình plugin.', 'success');
          break;

        case 'info':
          showToast(payload.message, 'success');
          break;

        case 'error':
          showToast(payload.message, 'error');
          break;
      }
    }
  };

  // Bind UI Events
  function bindEvents() {
    // Tabs
    document.querySelectorAll('.tab-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        document.querySelectorAll('.tab-btn').forEach((b) => b.classList.remove('active'));
        document.querySelectorAll('.tab-panel').forEach((p) => p.classList.remove('active'));
        btn.classList.add('active');
        $('tab-' + btn.dataset.tab).classList.add('active');
      });
    });

    // View mode switcher
    document.querySelectorAll('.mode-btn').forEach((btn) => {
      btn.addEventListener('click', () => setViewMode(btn.dataset.mode));
    });

    // Presets
    $('presetSelect').addEventListener('change', () => {
      const preset = state.presets.find((p) => p.id === $('presetSelect').value);
      if (!preset) return;
      $('promptInput').value = preset.prompt;
      $('negPromptInput').value = preset.negative_prompt;
      if (preset.denoise !== undefined) {
        $('denoiseSlider').value = preset.denoise;
        $('denoiseVal').textContent = Number(preset.denoise).toFixed(2);
      }
      if (preset.tile_strength !== undefined) {
        $('tileStrengthSlider').value = preset.tile_strength;
        $('tileStrengthVal').textContent = Number(preset.tile_strength).toFixed(2);
      }
      if (preset.controlnet_strength !== undefined) {
        $('cnStrengthSlider').value = preset.controlnet_strength;
        $('cnStrengthVal').textContent = Number(preset.controlnet_strength).toFixed(2);
      }
    });

    // Workflow profile
    $('profileSelect').addEventListener('change', updateProfileUI);

    // Fidelity mode chips
    const fidelityMap = {
      strict:   { denoise: 0.42, tile: 0.85, canny: 0.40 },
      balanced: { denoise: 0.54, tile: 0.72, canny: 0.50 },
      creative: { denoise: 0.68, tile: 0.35, canny: 0.75 }
    };
    document.querySelectorAll('.fidelity-chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        document.querySelectorAll('.fidelity-chip').forEach((c) => c.classList.remove('active'));
        chip.classList.add('active');
        const cfg = fidelityMap[chip.dataset.fidelity];
        if (!cfg) return;
        $('denoiseSlider').value = cfg.denoise;
        $('denoiseVal').textContent = cfg.denoise.toFixed(2);
        $('tileStrengthSlider').value = cfg.tile;
        $('tileStrengthVal').textContent = cfg.tile.toFixed(2);
        $('cnStrengthSlider').value = cfg.canny;
        $('cnStrengthVal').textContent = cfg.canny.toFixed(2);
      });
    });

    // Resolution chips
    document.querySelectorAll('.res-chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        document.querySelectorAll('.res-chip').forEach((c) => c.classList.remove('active'));
        chip.classList.add('active');
        $('widthInput').value = chip.dataset.w;
        $('heightInput').value = chip.dataset.h;
        $('dimBadge').textContent = `${chip.dataset.w} × ${chip.dataset.h}`;
      });
    });

    ['widthInput', 'heightInput'].forEach((id) => {
      $(id).addEventListener('input', () => {
        $('dimBadge').textContent = `${$('widthInput').value} × ${$('heightInput').value}`;
      });
    });

    // Sliders
    $('denoiseSlider').addEventListener('input', (e) => {
      $('denoiseVal').textContent = Number(e.target.value).toFixed(2);
    });
    $('tileStrengthSlider').addEventListener('input', (e) => {
      $('tileStrengthVal').textContent = Number(e.target.value).toFixed(2);
    });
    $('cnStrengthSlider').addEventListener('input', (e) => {
      $('cnStrengthVal').textContent = Number(e.target.value).toFixed(2);
    });
    $('stepsSlider').addEventListener('input', (e) => {
      $('stepsVal').textContent = e.target.value;
    });
    $('cfgSlider').addEventListener('input', (e) => {
      $('cfgVal').textContent = Number(e.target.value).toFixed(1);
    });

    // Seed buttons
    $('btnRandomSeed').addEventListener('click', () => {
      $('seedInput').value = -1;
    });
    $('btnLockSeed').addEventListener('click', () => {
      if (state.lastSeed !== null) {
        $('seedInput').value = state.lastSeed;
        showToast(`Đã khóa Seed: ${state.lastSeed}`, 'success');
      } else {
        showToast('Chưa có seed từ lần render trước.', '');
      }
    });

    // Sync select <-> manual fields
    $('checkpointSelect').addEventListener('change', (e) => {
      if (e.target.value) $('checkpointManual').value = e.target.value;
    });
    $('vaeSelect').addEventListener('change', (e) => {
      $('vaeManual').value = e.target.value;
    });
    $('tileCnSelect').addEventListener('change', (e) => {
      $('tileCnManual').value = e.target.value;
    });
    $('controlnetSelect').addEventListener('change', (e) => {
      $('controlnetManual').value = e.target.value;
    });

    // Action buttons
    $('btnTestConn').addEventListener('click', () => {
      callRuby('test_connection', $('serverUrlInput').value);
    });

    ['btnLaunchComfy', 'btnTopLaunchComfy'].forEach((id) => {
      const btn = $(id);
      if (btn) {
        btn.addEventListener('click', () => {
          callRuby('launch_comfyui');
        });
      }
    });

    $('btnQuickCapture').addEventListener('click', () => {
      callRuby('capture_viewport', collectSettings());
    });

    $('btnRender').addEventListener('click', () => {
      callRuby('start_render', collectSettings());
    });

    $('btnCancel').addEventListener('click', () => {
      callRuby('cancel_render');
    });

    $('btnSaveSettings').addEventListener('click', () => {
      callRuby('save_settings', collectSettings());
    });

    $('btnSaveAs').addEventListener('click', () => {
      callRuby('save_image_as', state.lastOutputPath || '');
    });

    $('btnOpenFolder').addEventListener('click', () => {
      callRuby('open_output_folder');
    });

    $('btnClearHistory').addEventListener('click', () => {
      callRuby('clear_history');
    });

    // Before/After drag slider
    const container = $('compareContainer');
    let dragging = false;

    function updateSliderFromEvent(clientX) {
      const rect = container.getBoundingClientRect();
      if (rect.width <= 0) return;
      let pct = ((clientX - rect.left) / rect.width) * 100;
      pct = Math.max(0, Math.min(100, pct));
      state.sliderPos = pct;
      container.style.setProperty('--pos', pct.toFixed(2) + '%');
    }

    container.addEventListener('pointerdown', (e) => {
      if (state.viewMode !== 'compare' || !state.hasBefore || !state.hasAfter) return;
      dragging = true;
      container.setPointerCapture(e.pointerId);
      updateSliderFromEvent(e.clientX);
    });

    container.addEventListener('pointermove', (e) => {
      if (!dragging) return;
      updateSliderFromEvent(e.clientX);
    });

    container.addEventListener('pointerup', () => {
      dragging = false;
    });
  }

  document.addEventListener('DOMContentLoaded', () => {
    bindEvents();
    callRuby('ready');
  });
})();
