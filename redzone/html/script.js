// Modern Redzone UI with Dynamic Colors
class ModernRedzoneUI {
    constructor() {
        this.isVisible = false;
        this.currentTab = 'kills';
        this.autoCloseTimer = null;
        this.serverName = 'MERCURY';
        this.config = {
            killFeed: {
                displayTime: 8000,
                maxEntries: 4
            }
        };
        this.init();
    }

    init() {
        window.addEventListener('message', (event) => {
            this.handleMessage(event.data);
        });

        document.addEventListener('keydown', (e) => {
            if (e.key === 'Escape' && this.isVisible) {
                this.close();
            }
        });

        setTimeout(() => {
            const closeBtn = document.getElementById('close-btn');
            if (closeBtn) {
                closeBtn.onclick = () => {
                    this.close();
                };
            }

            const tabButtons = document.querySelectorAll('.tab-btn');
            tabButtons.forEach(btn => {
                btn.onclick = () => {
                    this.switchTab(btn.getAttribute('data-tab'));
                };
            });
        }, 100);
    }

    handleMessage(data) {
        switch(data.type) {
            case 'init':
                if (data.serverName) {
                    this.serverName = data.serverName;
                    this.updateServerName();
                }
                if (data.uiColors) {
                    this.updateColors(data.uiColors);
                }
                if (data.config) {
                    this.config = data.config;
                }
                break;
            case 'showUI':
                this.show(data.stats, data.leaderboard);
                break;
            case 'hideUI':
                this.hide();
                break;
            case 'updateLeaderboard':
                if (data.leaderboard) {
                    this.updateLeaderboards(data.leaderboard);
                }
                break;
            case 'addKillFeed':
                if (data.data) {
                    this.addKillFeedEntry(data.data);
                }
                break;
            case 'clearKillFeed':
                this.clearKillFeed();
                break;
            case 'toggleRedzone':
                this.toggleRedzoneIndicator(data.show);
                break;
        }
    }

    updateServerName() {
        // Update all instances of MERCURY with the server name
        document.querySelectorAll('.header-title h1, .indicator-text').forEach(el => {
            el.textContent = el.textContent.replace('MERCURY', this.serverName);
            if (!el.textContent.includes(this.serverName)) {
                if (el.classList.contains('indicator-text')) {
                    el.textContent = this.serverName + ' REDZONE';
                }
            }
        });
    }

    updateColors(colors) {
        const root = document.documentElement;
        if (colors.primaryColor) {
            root.style.setProperty('--primary-purple', colors.primaryColor);
        }
        if (colors.secondaryColor) {
            root.style.setProperty('--secondary-purple', colors.secondaryColor);
        }
        if (colors.accentColor) {
            root.style.setProperty('--accent-purple', colors.accentColor);
        }
        
        // Update border glow to match primary color
        if (colors.primaryColor) {
            const rgb = this.hexToRgb(colors.primaryColor);
            if (rgb) {
                root.style.setProperty('--border-glow', `rgba(${rgb.r}, ${rgb.g}, ${rgb.b}, 0.3)`);
            }
        }
    }

    hexToRgb(hex) {
        const result = /^#?([a-f\d]{2})([a-f\d]{2})([a-f\d]{2})$/i.exec(hex);
        return result ? {
            r: parseInt(result[1], 16),
            g: parseInt(result[2], 16),
            b: parseInt(result[3], 16)
        } : null;
    }

    switchTab(tabName) {
        document.querySelectorAll('.tab-btn').forEach(btn => btn.classList.remove('active'));
        document.querySelectorAll('.leaderboard-tab').forEach(tab => tab.classList.remove('active'));
        
        const selectedBtn = document.querySelector(`[data-tab="${tabName}"]`);
        const selectedTab = document.getElementById(`${tabName}-tab`);
        
        if (selectedBtn) selectedBtn.classList.add('active');
        if (selectedTab) selectedTab.classList.add('active');
        
        this.currentTab = tabName;
    }
    
    close() {
        if (this.autoCloseTimer) {
            clearTimeout(this.autoCloseTimer);
            this.autoCloseTimer = null;
        }
        
        const ui = document.getElementById('redzone-ui');
        if (ui) {
            ui.style.display = 'none';
            ui.classList.add('hidden');
            this.isVisible = false;
            
            fetch(`https://${this.getResourceName()}/closeUI`, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json; charset=UTF-8',
                },
                body: JSON.stringify({})
            }).catch(() => {});
        }
    }

    getResourceName() {
        let resourceName = 'redzone';
        try {
            const url = window.location.href;
            const match = url.match(/nui:\/\/([^\/]+)/);
            if (match && match[1]) {
                resourceName = match[1];
            }
        } catch (e) {}
        return resourceName;
    }

    show(stats = {}, leaderboard = {}) {
        const ui = document.getElementById('redzone-ui');
        if (ui) {
            ui.style.display = 'block';
            ui.classList.remove('hidden');
            this.isVisible = true;
            
            this.updateStats(stats);
            
            if (leaderboard) {
                this.updateLeaderboards(leaderboard);
            }
        }
    }

    hide() {
        if (this.autoCloseTimer) {
            clearTimeout(this.autoCloseTimer);
            this.autoCloseTimer = null;
        }
        
        const ui = document.getElementById('redzone-ui');
        if (ui) {
            ui.style.display = 'none';
            ui.classList.add('hidden');
            this.isVisible = false;
        }
    }

    updateStats(stats) {
        if (stats.resetTimer) {
            this.initializeTimer(stats.resetTimer);
        }

        const sessionKills = document.getElementById('session-kills');
        if (sessionKills) {
            sessionKills.textContent = stats.sessionKills || 0;
        }

        const personalBest = document.getElementById('personal-best');
        if (personalBest) {
            personalBest.textContent = stats.personalBestStreak || 0;
        }

        const topKillerName = document.getElementById('top-killer-name');
        const topKillerKills = document.getElementById('top-killer-kills');
        if (topKillerName) topKillerName.textContent = stats.topKiller?.name || 'No data';
        if (topKillerKills) topKillerKills.textContent = `${stats.topKiller?.kills || 0} kills`;

        const bestStreakName = document.getElementById('best-streak-name');
        const bestStreakCount = document.getElementById('best-streak-count');
        if (bestStreakName) bestStreakName.textContent = stats.bestStreak?.name || 'No data';
        if (bestStreakCount) bestStreakCount.textContent = `${stats.bestStreak?.streak || 0} streak`;

        const playersCount = document.getElementById('players-count');
        const zoneMode = document.getElementById('zone-mode');
        if (playersCount) playersCount.textContent = stats.playersInZone || 0;
        if (zoneMode) zoneMode.textContent = stats.semiAutoOnly ? 'Semi-Auto Only' : 'All Weapons';

        this.updateRecentKills(stats.recentKills || []);
    }

    updateRecentKills(kills) {
        const container = document.getElementById('recent-kills');
        const countElement = document.getElementById('activity-count');
        
        if (container && countElement) {
            container.innerHTML = '';
            countElement.textContent = kills.length;
            
            kills.slice(0, 5).forEach(kill => {
                const killElement = document.createElement('div');
                killElement.className = 'recent-kill-item';
                killElement.innerHTML = `
                    <span class="kill-time">${this.formatTime(kill.timestamp)}</span>
                    <span class="killer" style="color: var(--primary-purple); font-weight: 600;">${this.escapeHtml(kill.killer)}</span>
                    <span style="color: var(--text-secondary);"> eliminated </span>
                    <span class="victim" style="color: var(--danger-color);">${this.escapeHtml(kill.victim)}</span>
                `;
                container.appendChild(killElement);
            });
        }
    }
    
    formatTime(timestamp) {
        const now = Date.now();
        const jsTimestamp = timestamp * 1000;
        const diff = now - jsTimestamp;
        
        if (diff < 0 || isNaN(diff)) {
            return "now";
        }
        
        const minutes = Math.floor(diff / 60000);
        const seconds = Math.floor((diff % 60000) / 1000);
        
        if (minutes > 0) {
            return `${minutes}m ago`;
        } else {
            return `${seconds}s ago`;
        }
    }

    toggleRedzoneIndicator(show) {
        const indicator = document.getElementById('redzone-indicator');
        if (show) {
            indicator.classList.remove('hidden');
        } else {
            indicator.classList.add('hidden');
        }
    }

    addKillFeedEntry(killData) {
        const killFeed = document.getElementById('kill-feed');
        if (!killFeed) return;
        
        const entry = document.createElement('div');
        entry.className = 'kill-entry';
        entry.dataset.timestamp = killData.timestamp;

        let streakInfo = '';
        let streakClass = '';
        if (killData.killStreak > 1) {
            if (killData.killStreak >= 10) {
                streakClass = 'legendary-streak';
            } else if (killData.killStreak >= 5) {
                streakClass = 'epic-streak';
            } else {
                streakClass = 'normal-streak';
            }
            streakInfo = `<div class="kill-streak-info ${streakClass}">🔥 ${killData.killStreak} Kill Streak!</div>`;
        }

        let weaponIcon = '💀';
        if (killData.weapon) {
            const weapon = killData.weapon.toLowerCase();
            if (weapon.includes('rifle') || weapon.includes('assault')) weaponIcon = '🔫';
            else if (weapon.includes('pistol')) weaponIcon = '🔫';
            else if (weapon.includes('sniper')) weaponIcon = '🎯';
            else if (weapon.includes('shotgun')) weaponIcon = '💥';
            else if (weapon.includes('knife')) weaponIcon = '🗡️';
            else if (weapon.includes('grenade')) weaponIcon = '💣';
        }

        entry.innerHTML = `
            <div class="kill-main">
                <span class="weapon-icon">${weaponIcon}</span>
                <div class="kill-text">
                    <span class="killer">${this.escapeHtml(killData.killer)}</span>
                    <span class="eliminated">eliminated</span>
                    <span class="victim">${this.escapeHtml(killData.victim)}</span>
                </div>
            </div>
            ${streakInfo}
        `;

        killFeed.insertBefore(entry, killFeed.firstChild);

        setTimeout(() => {
            if (entry.parentNode) {
                entry.classList.add('removing');
                setTimeout(() => {
                    if (entry.parentNode) {
                        entry.remove();
                    }
                }, 300);
            }
        }, this.config?.killFeed?.displayTime || 8000);

        const maxEntries = this.config?.killFeed?.maxEntries || 4;
        const entries = killFeed.querySelectorAll('.kill-entry');
        if (entries.length > maxEntries) {
            for (let i = maxEntries; i < entries.length; i++) {
                if (entries[i] && entries[i].parentNode) {
                    entries[i].classList.add('removing');
                    setTimeout(() => {
                        if (entries[i] && entries[i].parentNode) {
                            entries[i].remove();
                        }
                    }, 200);
                }
            }
        }
    }

    clearKillFeed() {
        const killFeed = document.getElementById('kill-feed');
        if (killFeed) {
            const entries = killFeed.querySelectorAll('.kill-entry');
            entries.forEach(entry => {
                entry.classList.add('removing');
            });
            
            setTimeout(() => {
                killFeed.innerHTML = '';
            }, 300);
        }
    }

    updateLeaderboards(data) {
        if (!data) return;

        if (data.kills) {
            this.updateLeaderboard('kills', data.kills, 'kills');
        }
        if (data.streak) {
            this.updateLeaderboard('streak', data.streak, 'best_streak');
        }
        if (data.kdr) {
            this.updateLeaderboard('kdr', data.kdr, 'kdr');
        }
    }

    updateLeaderboard(type, players, statField) {
        const container = document.getElementById(`${type}Leaderboard`);
        if (!container) return;

        container.innerHTML = '';

        if (!players || players.length === 0) {
            container.innerHTML = '<div class="leaderboard-loading">No data available</div>';
            return;
        }

        players.forEach((player, index) => {
            const div = document.createElement('div');
            div.className = 'leaderboard-item';
            
            let statValue = '';
            if (statField === 'kdr') {
                const kills = player.kills || 0;
                const deaths = player.deaths || 0;
                statValue = deaths > 0 ? (kills / deaths).toFixed(2) : kills.toFixed(2);
            } else {
                statValue = player[statField] || player.killStreak || player.best_streak || 0;
            }

            div.innerHTML = `
                <div class="leaderboard-rank rank-${index + 1}">${index + 1}</div>
                <div class="leaderboard-name">${this.escapeHtml(player.name || 'Unknown')}</div>
                <div class="leaderboard-stat">${statValue}</div>
            `;

            container.appendChild(div);
        });
    }

    initializeTimer(timerData) {
        this.stopTimerUpdates();
        
        if (!timerData || !timerData.totalSeconds) {
            const resetCountdown = document.getElementById('reset-countdown');
            if (resetCountdown) {
                resetCountdown.textContent = '-- days -- hours -- minutes -- seconds';
            }
            return;
        }
        
        this.remainingSeconds = timerData.totalSeconds;
        this.updateTimerDisplay();
        this.startTimerUpdates();
    }
    
    updateTimerDisplay() {
        const resetCountdown = document.getElementById('reset-countdown');
        if (!resetCountdown) return;
        
        if (this.remainingSeconds <= 0) {
            resetCountdown.textContent = '0 days 00:00:00';
            this.stopTimerUpdates();
            return;
        }
        
        const days = Math.floor(this.remainingSeconds / 86400);
        const hours = Math.floor((this.remainingSeconds % 86400) / 3600);
        const minutes = Math.floor((this.remainingSeconds % 3600) / 60);
        const seconds = this.remainingSeconds % 60;
        
        resetCountdown.textContent = `${days} days ${hours.toString().padStart(2, '0')}:${minutes.toString().padStart(2, '0')}:${seconds.toString().padStart(2, '0')}`;
    }

    startTimerUpdates() {
        if (this.timerInterval) {
            clearInterval(this.timerInterval);
        }
        
        this.timerInterval = setInterval(() => {
            if (this.isVisible && this.remainingSeconds > 0) {
                this.remainingSeconds--;
                this.updateTimerDisplay();
            } else if (this.remainingSeconds <= 0) {
                this.stopTimerUpdates();
            }
        }, 1000);
    }

    stopTimerUpdates() {
        if (this.timerInterval) {
            clearInterval(this.timerInterval);
            this.timerInterval = null;
        }
    }

    escapeHtml(text) {
        if (!text) return '';
        const map = {
            '&': '&amp;',
            '<': '&lt;',
            '>': '&gt;',
            '"': '&quot;',
            "'": '&#039;'
        };
        return text.replace(/[&<>"']/g, function(m) { return map[m]; });
    }
}

document.addEventListener('DOMContentLoaded', () => {
    window.redzoneUI = new ModernRedzoneUI();
});