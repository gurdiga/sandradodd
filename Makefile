.ONESHELL:
SHELL=/bin/bash

srcdir=$(dir $(realpath $(firstword $(MAKEFILE_LIST))))

NODE_VERSION=`cat .nvmrc`
NODE=~/.nvm/versions/node/$(NODE_VERSION)/bin/node
NPM=~/.nvm/versions/node/$(NODE_VERSION)/bin/npm
DROPPY_EXECUTABLE=./node_modules/.bin/droppy
DROPPY=$(NODE) $(DROPPY_EXECUTABLE)

default:
	@echo make what?

update-deps: update-apt-deps update-npm-deps

update-apt-deps:
	apt-get update \
		&& apt-get upgrade \
		&& apt-get dist-upgrade \
		&& apt-get autoremove

update-npm-deps:
	npm update --global --production

check-nginx-config:
	nginx -t

install: \
	dotfiles \
	/usr/sbin/nginx \
	/etc/nginx/sites-enabled/default \
	/etc/nginx/conf.d/cloudflare-realip.conf \
	/etc/logrotate.d/droppy \
	/etc/apticron/apticron.conf \
	/etc/cron.d/apticron \
	/etc/apt/sources.list.d/ubuntu.sources \
	/etc/apt/sources.list.d/third-party.sources \
	/usr/bin/unzip \
	/usr/bin/certbot \
	/usr/lib/x86_64-linux-gnu/libatomic.so.1 \
	$(DROPPY_EXECUTABLE) \
	/usr/bin/recode \
	/usr/bin/uchardet \
	/usr/bin/htop

/usr/bin/htop:
	apt-get install htop

/usr/bin/uchardet:
	apt-get install uchardet

/usr/bin/recode:
	apt-get install recode

$(DROPPY_EXECUTABLE):
	npm install
	touch $@
	@echo Add something like this to crontab:
	@echo '    @reboot cd sandradodd && make start-droppy'

$(NODE):
	@echo 'Use nvm to install the latest LTS Node.'

# Node 26+ prebuilt binaries link against it; Ubuntu doesn’t ship it by default.
/usr/lib/x86_64-linux-gnu/libatomic.so.1:
	apt-get install libatomic1

/usr/bin/certbot:
	apt-get install python3-certbot-nginx
	touch $@
	@echo There should also be an entry in the crontab file here.

/usr/sbin/nginx:
	apt-get install nginx

/etc/nginx/sites-enabled/default:
	ln -svf $(srcdir)etc/nginx/sites-enabled/default $@

/etc/nginx/conf.d/cloudflare-realip.conf:
	ln -svf $(srcdir)etc/nginx/conf.d/cloudflare-realip.conf $@

/etc/logrotate.d/droppy:
	ln -svf $(srcdir)etc/logrotate.d/droppy $@

/etc/apticron/apticron.conf:
	ln -svf $(srcdir)etc/apticron/apticron.conf $@

/etc/cron.d/apticron:
	ln -svf $(srcdir)etc/cron.d/apticron $@

/etc/apt/sources.list.d/ubuntu.sources:
	ln -svf $(srcdir)etc/apt/sources.list.d/ubuntu.sources $@

/etc/apt/sources.list.d/third-party.sources:
	ln -svf $(srcdir)etc/apt/sources.list.d/third-party.sources $@

/usr/bin/unzip:
	apt-get install unzip

DOTFILES=\
	.bashrc \
	.bash_aliases \
	.bashrc_local \
	.gitconfig \
	.droppy

dotfiles:
	for f in $(DOTFILES); do
		ln -vfs $(srcdir)$$f ~/
	done

SITE_ROOT=/var/www/site

start-droppy:
	$(DROPPY) start \
		--configdir ~/.droppy/config/ \
		--filesdir $(SITE_ROOT) \
		--log /var/log/droppy.log \
		--daemon

stop-droppy:
	pkill -F $$HOME/.droppy/config/droppy.pid

restart-droppy: stop-droppy start-droppy

restart-nginx:
	systemctl restart nginx

reset-droppy-password:
	@read -p "New password for sandra: " password; \
	$(DROPPY) add sandra "$$password" p
	make restart-droppy

reset-droppy-password-holly:
	@read -p "New password for HollyDodd: " password; \
	$(DROPPY) add HollyDodd "$$password" p
	make restart-droppy

# Prints only on failure, so that cron emails only when there is something to fix.
# Not `npm outdated`: it has no “latest” for droppy’s tarball URL, so it never reports.
# $(NODE) is explicit because npm’s shebang finds Ubuntu’s old Node under cron.
check-npm-audit:
	@out=$$($(NODE) $(NPM) audit 2>&1) || echo "$$out"

new-ssl-certificate:
	# - Comment out SSH-related lines in nginx config
	# - Add server config in nginx
	#
	# and then
	#
	#   certbot certonly --nginx
	#

logs:
	du -sh /var/log
	du -sh /var/log/* | sort -rh | head

email: smtp
smtp:
	# https://hakanu.net/linux/2017/04/23/making-crontab-send-email-through-mailgun/

commit-changes:
	@cd $(SITE_ROOT)
	git add .
	if ! git diff-index --quiet HEAD --; then
		GIT_SSH_COMMAND='ssh -i ~/.ssh/id_ed25519' \
		git commit -m "`date`" \
			--author="Sandra Dodd <sandra@sandradodd.com>"
		git push
		echo https://github.com/gurdiga/sandradodd.com/commit/`git rev-parse HEAD`
	fi

.PHONY: crontab
crontab:
	crontab < crontab

backup:
	rsync \
		-avz \
		--exclude='albums/' \
		--exclude='archive/' \
		root@ssh.sandradodd.com:/var/www/site/ \
		~/tmp/sandradodd.com-backup/

e: edit
edit:
	code -n .
