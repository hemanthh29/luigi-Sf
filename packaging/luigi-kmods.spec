Name:       luigi-kmods
Summary:    Kernel modules matching hybris-boot.img for Realme 10 Pro 5G (luigi)
Version:    5.4.280
Release:    1.g3c6999c6de88
Group:      System/Kernel
License:    GPLv2
BuildArch:  noarch
Source0:    kmods_5.4.280-qgki-g3c6999c6de88.tar
AutoReqProv: no
Provides:   luigi-kmods = %{version}-%{release}

%define kver 5.4.280-qgki-g3c6999c6de88

%description
Out-of-tree and vendor_dlkm kernel modules matching the luigi hybris-boot.img
kernel (%{kver}), required for Wi-Fi, mobile data, audio, camera, and display.

%prep
# Unpacked directly in %%install

%build

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/lib/modules/%{kver}
tar -xf %{SOURCE0} -C %{buildroot}/lib/modules/%{kver}

%post
/sbin/depmod -a %{kver} 2>/dev/null || true

%files
%defattr(-,root,root,-)
/lib/modules/%{kver}
