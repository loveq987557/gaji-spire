/* 茄芷袋尖塔 — Web Audio API 程序式音效與手機觸覺震動模組
 * 支援 iOS Safari / Android Chrome 首次觸碰自動解鎖音訊與靜音開關。
 */
(function (root) {
  'use strict';

  var MUTE_KEY = 'gaji_spire_muted_v1';
  var ctx = null;
  var muted = false;

  try {
    if (typeof localStorage !== 'undefined') {
      muted = localStorage.getItem(MUTE_KEY) === '1';
    }
  } catch (e) {
    muted = false;
  }

  function ensureContext() {
    if (typeof window === 'undefined') return null;
    var AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (!AudioCtx) return null;
    if (!ctx) {
      try {
        ctx = new AudioCtx();
      } catch (e) {
        return null;
      }
    }
    if (ctx && ctx.state === 'suspended') {
      ctx.resume().catch(function () {});
    }
    return ctx;
  }

  function unlock() {
    var ac = ensureContext();
    if (!ac) return;
    if (ac.state === 'suspended') {
      ac.resume().catch(function () {});
    }
  }

  if (typeof window !== 'undefined') {
    ['touchstart', 'pointerdown', 'click'].forEach(function (evt) {
      window.addEventListener(evt, unlock, { passive: true, once: false });
    });
  }

  function tone(freq, duration, type, gainVal, delay, endFreq) {
    if (muted) return;
    var ac = ensureContext();
    if (!ac) return;
    var now = ac.currentTime + (delay || 0);
    var osc = ac.createOscillator();
    var gain = ac.createGain();
    osc.type = type || 'sine';
    osc.frequency.setValueAtTime(freq, now);
    if (endFreq && endFreq !== freq) {
      osc.frequency.exponentialRampToValueAtTime(Math.max(20, endFreq), now + duration);
    }
    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.linearRampToValueAtTime(gainVal || 0.12, now + 0.012);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);
    osc.connect(gain);
    gain.connect(ac.destination);
    osc.start(now);
    osc.stop(now + duration + 0.02);
  }

  function haptic(ms) {
    try {
      if (typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function') {
        navigator.vibrate(ms || 12);
      }
    } catch (e) {
      // iOS Safari 不支援 vibrate，安全忽略
    }
  }

  function play(name) {
    if (muted) return;
    switch (name) {
      case 'click':
        tone(520, 0.055, 'triangle', 0.08, 0, 620);
        haptic(8);
        break;
      case 'card_play':
        tone(340, 0.09, 'triangle', 0.11, 0, 560);
        tone(680, 0.07, 'sine', 0.07, 0.04, 820);
        haptic(14);
        break;
      case 'hit':
        tone(160, 0.14, 'sawtooth', 0.14, 0, 65);
        tone(110, 0.11, 'square', 0.09, 0.02, 50);
        haptic(26);
        break;
      case 'block':
        tone(420, 0.09, 'triangle', 0.10, 0, 520);
        tone(640, 0.12, 'sine', 0.08, 0.04, 600);
        haptic(12);
        break;
      case 'heal':
        tone(440, 0.11, 'sine', 0.09, 0, 554);
        tone(659, 0.16, 'sine', 0.09, 0.08, 880);
        break;
      case 'poison':
        tone(280, 0.10, 'sawtooth', 0.07, 0, 210);
        tone(220, 0.12, 'triangle', 0.07, 0.06, 170);
        break;
      case 'summon':
        tone(392, 0.10, 'triangle', 0.10, 0, 523);
        tone(523, 0.12, 'triangle', 0.10, 0.07, 659);
        tone(784, 0.18, 'sine', 0.09, 0.14, 880);
        haptic(20);
        break;
      case 'coin':
        tone(987, 0.07, 'sine', 0.10, 0, 1046);
        tone(1318, 0.15, 'sine', 0.10, 0.06, 1396);
        haptic(10);
        break;
      case 'upgrade':
        tone(523, 0.10, 'triangle', 0.10, 0);
        tone(659, 0.10, 'triangle', 0.10, 0.08);
        tone(784, 0.12, 'triangle', 0.10, 0.16);
        tone(1046, 0.22, 'sine', 0.11, 0.24);
        haptic(22);
        break;
      case 'bag_swallow':
        tone(220, 0.18, 'sine', 0.11, 0, 480);
        tone(330, 0.24, 'triangle', 0.10, 0.10, 140);
        haptic(30);
        break;
      case 'turn_end':
        tone(380, 0.08, 'triangle', 0.08, 0, 290);
        break;
      case 'victory':
        tone(523, 0.12, 'triangle', 0.11, 0);
        tone(659, 0.12, 'triangle', 0.11, 0.11);
        tone(784, 0.14, 'triangle', 0.11, 0.22);
        tone(1046, 0.34, 'sine', 0.12, 0.34);
        haptic([20, 40, 35]);
        break;
      case 'defeat':
        tone(330, 0.18, 'triangle', 0.11, 0, 293);
        tone(277, 0.20, 'triangle', 0.10, 0.16, 247);
        tone(220, 0.34, 'sine', 0.11, 0.34, 174);
        haptic(45);
        break;
      default:
        tone(480, 0.05, 'sine', 0.06);
        break;
    }
  }

  function isMuted() {
    return muted;
  }

  function toggleMute() {
    muted = !muted;
    try {
      if (typeof localStorage !== 'undefined') {
        localStorage.setItem(MUTE_KEY, muted ? '1' : '0');
      }
    } catch (e) {}
    if (!muted) play('click');
    return muted;
  }

  var api = {
    play: play,
    haptic: haptic,
    isMuted: isMuted,
    toggleMute: toggleMute,
    unlock: unlock
  };

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    root.GajiSfx = api;
  }
})(typeof window !== 'undefined' ? window : globalThis);
