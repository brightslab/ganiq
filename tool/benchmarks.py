from decimal import *
from datetime import date
getcontext().prec=140
D=Decimal
def pi():
    # Machin
    def at(x):
        t=D(1)/x; s=t; n=1; x2=x*x
        while abs(t)>D(10)**-135:
            t=-t/x2; n+=2; s+=t/n
        return s
    return 4*(4*at(5)-at(239))
print('pi',str(pi())[:112]); print('ln2',str(D(2).ln())[:92]); print('ln10',str(D(10).ln())[:92]); print('e',str(D(1).exp())[:60])
getcontext().prec=50
q=lambda x:str(D(x).quantize(D('0.01'),ROUND_HALF_UP))
def emi(P,r,n):
    i=D(r)/1200; return D(P)/n if i==0 else D(P)*i*(1+i)**n/((1+i)**n-1)
for a in [(100000,'12',12),(2500000,'8.5',240),(5000000,'9',360),(1000000,'10.5',120),(500000,'0',60),(100000,'12',1),(10**12,'36',360),(200000,'6.5',360)]:
    print('EMI',a,q(emi(*a)), 'raw int',q(emi(*a)*a[2]-a[0]))
def sched(P,r,n):
    i=D(r)/1200; e=D(q(emi(P,r,n))); b=D(P); ti=0;c=0
    while b>0:
        c+=1; I=D(q(b*i)); 
        if c==n or b+I<=e: pay=b+I
        else: pay=e
        b=b+I-pay; ti+=I; last=pay
    return c,ti,last
print('sched',sched(2500000,'8.5',240),sched(100000,'12',12))
def fd(P,r,m,t): return D(P)*(1+D(r)/100/m)**(D(m)*D(t))
print('FD qtr 100000 7% 5y',q(fd(100000,'7',4,5)),'mon',q(fd(100000,'7',12,5)),'yr',q(fd(100000,'7',1,5)),'half 1.5y',q(fd(100000,'7',2,D('1.5'))))
print('FD monthly payout 100000 7%',q(D(100000)*((1+D(7)/400)**(D(1)/3)-1)))
def rd(R,r,m,n):
    g=(1+D(r)/100/m)**(D(m)/12); return sum(D(R)*g**k for k in range(1,n+1))
print('RD 5000 7% 12 q',q(rd(5000,'7',4,12)),'m',q(rd(5000,'7',12,12)),'q60',q(rd(5000,'7',4,60)),'q 1000 6.5 24',q(rd(1000,'6.5',4,24)),'1mo m',q(rd(5000,'7',12,1)))
def sip(P,r,n,step=0):
    i=D(r)/1200;b=D(0);p=D(P);inv=0
    for k in range(n):
        if k and k%12==0: p=p*(1+D(step)/100)
        b=(b+p)*(1+i); inv+=p
    return q(b),q(inv)
print('SIP 1000 12 120',sip(1000,'12',120),'25000 12 240',sip(25000,'12',240),'step 10% 10000 12 120',sip(10000,'12',120,10),'0%',sip(1000,'0',12))
def swp(P,w,r,n):
    i=D(r)/1200;b=D(P);t=0
    for k in range(1,n+1):
        b=b*(1+i); x=min(b,D(w)); b-=x; t+=x
        if b==0: return k,q(b),q(t)
    return n,q(b),q(t)
print('SWP 1000000 8000 8 120',swp(1000000,8000,'8',120),'deplete',swp(100000,10000,'8',120))
print('lump 100000 12 10',q(D(100000)*D('1.12')**10),'real 6%',q(D(100000)*D('1.12')**10/D('1.06')**10))
fl=[(-10000,date(2008,1,1)),(2750,date(2008,3,1)),(4250,date(2008,10,30)),(3250,date(2009,2,15)),(2750,date(2009,4,1))]
def npv(r): return sum(D(c)*(1+r)**(-D((d-fl[0][1]).days)/365) for c,d in fl)
lo,hi=D(0),D(1)
for _ in range(120):
    m=(lo+hi)/2
    if npv(m)>0: lo=m
    else: hi=m
print('xirr',str(lo)[:20]); print('cagr 100000->200000 5y',str((D(2))**(D(1)/5)-1)[:20])
print('BMI 70/1.75',D(70)/(D('1.75')**2)); print('sqrt2',str(D(2).sqrt())[:42]); print('2^0.5 ln3',str(D(3).ln())[:42],str(D(3).exp())[:42])
import math; print(math.sin(1),math.atan(2.5),math.cos(100),math.sinh(1.2))
print(date(2024,2,29)-date(2000,2,29))
